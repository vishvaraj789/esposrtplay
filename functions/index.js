"use strict";

const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");

initializeApp();

// The app calls this region (see wallet_repository.dart).
const REGION = "asia-south1";

/**
 * Tells the Add Money sheet where to send the payment and the allowed range.
 * Reads Firestore document  config/payment :
 *   upiId      (string)  e.g. "yourname@okaxis"
 *   payeeName  (string)  optional, shown in the UPI app
 *   minAmount  (number)  optional, default 10
 *   maxAmount  (number)  optional, default 50000
 * Only signed-in players can call it.
 */
exports.getDepositInfo = onCall({ region: REGION }, async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Please sign in again.");
  }

  const cfg = (await getFirestore().doc("config/payment").get()).data() || {};

  const upiId = typeof cfg.upiId === "string" ? cfg.upiId.trim() : "";
  if (!/^[A-Za-z0-9._-]{2,256}@[A-Za-z]{2,64}$/.test(upiId)) {
    throw new HttpsError("failed-precondition", "Adding money is not set up yet.");
  }

  let minAmount = Number(cfg.minAmount);
  let maxAmount = Number(cfg.maxAmount);
  if (!Number.isFinite(minAmount) || minAmount < 1) minAmount = 10;
  if (!Number.isFinite(maxAmount) || maxAmount < minAmount) maxAmount = Math.max(50000, minAmount);

  return {
    upiId,
    payeeName: typeof cfg.payeeName === "string" && cfg.payeeName.trim() ? cfg.payeeName.trim() : "EsportPlay",
    minAmount: Math.floor(minAmount),
    maxAmount: Math.floor(maxAmount),
  };
});

// ---------------------------------------------------------------------------
// Wallet requests (deposits + withdrawals). The balance changes ONLY here.
// Collections used:
//   depositRequests/{uid}_{utr}   written by the app  (status: pending)
//   withdrawalRequests/{id}       written by requestWithdrawal
//   users/{uid}.walletBalance     rupees
//   users/{uid}/transactions/{id} ledger shown in the player's history
// ---------------------------------------------------------------------------

// Same account the app treats as admin (lib/core/constants/admin_config.dart).
const ADMIN_EMAIL = "vaghelavishvrajsinh010@gmail.com";

function requireAdmin(request) {
  if (!request.auth) throw new HttpsError("unauthenticated", "Please sign in again.");
  const t = request.auth.token;
  const isAdmin =
    t.admin === true ||
    (typeof t.email === "string" && t.email.toLowerCase() === ADMIN_EMAIL.toLowerCase() && t.email_verified === true);
  if (!isAdmin) throw new HttpsError("permission-denied", "Admins only.");
}

const toMs = (ts) => (ts && ts.toMillis ? ts.toMillis() : 0);

exports.adminListWalletRequests = onCall({ region: REGION }, async (request) => {
  requireAdmin(request);
  const db = getFirestore();
  const [dep, wd] = await Promise.all([
    db.collection("depositRequests").where("status", "==", "pending").limit(100).get(),
    db.collection("withdrawalRequests").where("status", "==", "pending").limit(100).get(),
  ]);
  const shape = (d) => {
    const x = d.data();
    return {
      id: d.id,
      uid: x.uid || "",
      amount: x.amount || 0,
      utr: x.utr || null,
      destination: x.destination || null,
      createdAtMs: toMs(x.createdAt),
    };
  };
  const byNewest = (a, b) => b.createdAtMs - a.createdAtMs;
  return {
    deposits: dep.docs.map(shape).sort(byNewest),
    withdrawals: wd.docs.map(shape).sort(byNewest),
  };
});

exports.reviewDeposit = onCall({ region: REGION }, async (request) => {
  requireAdmin(request);
  const { depositId, action, note } = request.data || {};
  if (typeof depositId !== "string" || !["approve", "reject"].includes(action)) {
    throw new HttpsError("invalid-argument", "Bad request.");
  }
  const db = getFirestore();
  const ref = db.collection("depositRequests").doc(depositId);

  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError("not-found", "Deposit request not found.");
    const d = snap.data();
    if (d.status !== "pending") throw new HttpsError("failed-precondition", "Already reviewed.");

    if (action === "reject") {
      tx.update(ref, {
        status: "rejected", note: String(note || ""),
        reviewedBy: request.auth.uid, reviewedAt: FieldValue.serverTimestamp(),
      });
      return;
    }

    const amount = Number(d.amount);
    if (!Number.isFinite(amount) || amount <= 0) throw new HttpsError("failed-precondition", "Invalid amount.");
    const userRef = db.collection("users").doc(d.uid);
    tx.set(userRef, { walletBalance: FieldValue.increment(amount) }, { merge: true });
    // Same id as the request, so the ledger entry can never be created twice.
    tx.set(userRef.collection("transactions").doc(depositId), {
      type: "deposit", amount, status: "completed",
      description: `UPI deposit (UTR ${d.utr})`,
      createdAt: FieldValue.serverTimestamp(),
    });
    tx.update(ref, {
      status: "approved", reviewedBy: request.auth.uid, reviewedAt: FieldValue.serverTimestamp(),
    });
  });
  return "ok";
});

exports.requestWithdrawal = onCall({ region: REGION }, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Please sign in again.");
  const amount = Math.floor(Number(request.data && request.data.amount));
  const destination = String((request.data && request.data.destination) || "").trim();
  if (!Number.isFinite(amount) || amount < 1) throw new HttpsError("invalid-argument", "Enter a valid amount.");
  if (!/^[A-Za-z0-9._-]{2,256}@[A-Za-z]{2,64}$/.test(destination)) {
    throw new HttpsError("invalid-argument", "Enter a valid UPI ID.");
  }
  const db = getFirestore();
  const uid = request.auth.uid;
  const userRef = db.collection("users").doc(uid);
  const wdRef = db.collection("withdrawalRequests").doc();

  await db.runTransaction(async (tx) => {
    const u = await tx.get(userRef);
    const balance = Number((u.data() || {}).walletBalance) || 0;
    if (balance < amount) throw new HttpsError("failed-precondition", "Not enough balance.");
    tx.update(userRef, { walletBalance: FieldValue.increment(-amount) }); // hold the money now
    tx.set(wdRef, { uid, amount, destination, status: "pending", createdAt: FieldValue.serverTimestamp() });
    tx.set(userRef.collection("transactions").doc(wdRef.id), {
      type: "withdrawal", amount, status: "pending",
      description: `Withdrawal to ${destination}`, createdAt: FieldValue.serverTimestamp(),
    });
  });
  return "ok";
});

exports.reviewWithdrawal = onCall({ region: REGION }, async (request) => {
  requireAdmin(request);
  const { withdrawalId, action, payoutRef, note } = request.data || {};
  if (typeof withdrawalId !== "string" || !["approve", "reject"].includes(action)) {
    throw new HttpsError("invalid-argument", "Bad request.");
  }
  const db = getFirestore();
  const ref = db.collection("withdrawalRequests").doc(withdrawalId);

  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError("not-found", "Withdrawal not found.");
    const w = snap.data();
    if (w.status !== "pending") throw new HttpsError("failed-precondition", "Already reviewed.");
    const userRef = db.collection("users").doc(w.uid);
    const txnRef = userRef.collection("transactions").doc(withdrawalId);
    const meta = { reviewedBy: request.auth.uid, reviewedAt: FieldValue.serverTimestamp() };

    if (action === "approve") {
      tx.update(ref, { status: "paid", payoutRef: String(payoutRef || ""), ...meta });
      tx.set(txnRef, { status: "completed" }, { merge: true });
    } else {
      tx.update(ref, { status: "rejected", note: String(note || ""), ...meta });
      tx.set(txnRef, { status: "rejected" }, { merge: true });
      tx.set(userRef, { walletBalance: FieldValue.increment(Number(w.amount)) }, { merge: true }); // refund
    }
  });
  return "ok";
});

// ---------------------------------------------------------------------------
// Tournaments: joinTournament, cancelRegistration, deleteTournament.
//   tournaments/{id}                              fields as in tournament_model.dart
//   tournaments/{id}/registrations/{regId}        regId = teamId (Duo/Squad) or uid (Solo)
//   tournaments/{id}/registrations/{regId}/private/roster   { members: [...] }
//   teams/{teamId}  { name, logoUrl, captainUid, memberUids }
//   users/{uid}     { fullName, nickname, freeFireUid }
// ---------------------------------------------------------------------------

const REQUIRED_PLAYERS = { solo: 1, duo: 2, squad: 4, clashSquad: 4 };
const ACTIVE = ["pending", "approved"];

// Same rule as Tournament.cancelDeadline in the app.
function cancelDeadlineMs(t) {
  if (t.registrationEnd && t.registrationEnd.toMillis) return t.registrationEnd.toMillis();
  return t.startTime.toMillis() - 60 * 60 * 1000;
}

// Runs every check. `tx` is a transaction, or null for a read-only dry run.
async function evaluateJoin(db, tx, uid, data) {
  const read = (x) => (tx ? tx.get(x) : x.get());
  const issues = [];
  const tournamentId = String((data && data.tournamentId) || "");
  const out = { issues, requiredPlayers: 1 };
  if (!tournamentId) { issues.push("Tournament not specified."); return out; }

  const tRef = db.collection("tournaments").doc(tournamentId);
  const tSnap = await read(tRef);
  if (!tSnap.exists) { issues.push("This tournament no longer exists."); return out; }
  const t = tSnap.data();
  const mode = t.mode || "squad";
  const required = REQUIRED_PLAYERS[mode] || 4;
  out.requiredPlayers = required;
  out.tRef = tRef;

  const now = Date.now();
  if (t.isPublished === false) issues.push("This tournament is not open yet.");
  if ((t.status || "upcoming") !== "upcoming") issues.push("Registration is closed for this tournament.");
  if (t.registrationStart && t.registrationStart.toMillis() > now) issues.push("Registration has not opened yet.");
  if (t.registrationEnd && t.registrationEnd.toMillis() < now) issues.push("Registration has closed.");
  if ((t.currentParticipants || 0) >= (t.maxParticipants || 0)) issues.push("This tournament is full.");

  // Who is entering.
  const solo = mode === "solo";
  let memberUids;
  let regId;
  let team = null;
  if (solo) {
    memberUids = [uid];
    regId = uid;
  } else {
    const teamId = String((data && data.teamId) || "");
    if (!teamId) { issues.push("Choose a team first."); return out; }
    const teamSnap = await read(db.collection("teams").doc(teamId));
    if (!teamSnap.exists) { issues.push("That team no longer exists."); return out; }
    team = teamSnap.data();
    if (team.captainUid !== uid) issues.push("Only the team captain can register the team.");
    memberUids = Array.isArray(team.memberUids) ? team.memberUids : [];
    if (memberUids.length !== required) {
      issues.push(`${mode === "duo" ? "Duo" : "Squad"} needs exactly ${required} players; your team has ${memberUids.length}.`);
    }
    regId = teamId;
  }
  out.regId = regId;
  out.team = team;
  out.solo = solo;

  // Free Fire UIDs.
  const roster = [];
  const userSnaps = await Promise.all(memberUids.map((m) => read(db.collection("users").doc(m))));
  userSnaps.forEach((s, i) => {
    const u = s.exists ? s.data() : {};
    const ffUid = String(u.freeFireUid || "").trim();
    const nickname = String(u.nickname || "").trim();
    const name = String(u.fullName || u.name || nickname || "Player");
    if (!ffUid) issues.push(`${nickname || name} needs to add a Free Fire UID in their profile.`);
    roster.push({ uid: memberUids[i], name, nickname, freeFireUid: ffUid });
  });
  out.roster = roster;

  // Already registered (this entry, or any of these players in another entry).
  const regsRef = tRef.collection("registrations");
  const existing = await read(regsRef.doc(regId));
  if (existing.exists && ACTIVE.includes(existing.data().status || "approved")) {
    issues.push("You are already registered for this tournament.");
  } else if (existing.exists && existing.data().status === "rejected") {
    issues.push("This entry was rejected by the organisers.");
  }
  if (memberUids.length > 0 && memberUids.length <= 30) {
    const clash = await read(regsRef.where("memberUids", "array-contains-any", memberUids));
    clash.docs.forEach((d) => {
      if (d.id !== regId && ACTIVE.includes(d.data().status || "approved")) {
        issues.push("A player in this entry is already registered with another team.");
      }
    });
  }
  // Entry fee is charged to the person registering, from their wallet.
  const fee = Math.max(0, Number(t.entryFee) || 0);
  out.entryFee = fee;
  if (fee > 0) {
    const me = await read(db.collection("users").doc(uid));
    const balance = Number((me.exists ? me.data() : {}).walletBalance) || 0;
    if (balance < fee) {
      issues.push(`Not enough wallet balance. Entry fee is \u20B9${fee}, your balance is \u20B9${balance}. Add money and try again.`);
    }
  }
  out.memberUids = memberUids;
  out.tournament = t;
  return out;
}

exports.joinTournament = onCall({ region: REGION }, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Please sign in again.");
  const uid = request.auth.uid;
  const data = request.data || {};
  const db = getFirestore();

  if (data.dryRun === true) {
    const r = await evaluateJoin(db, null, uid, data);
    const issues = [...new Set(r.issues)];
    return { eligible: issues.length === 0, issues, requiredPlayers: r.requiredPlayers, entryFee: r.entryFee || 0 };
  }

  const regId = await db.runTransaction(async (tx) => {
    const r = await evaluateJoin(db, tx, uid, data);
    const issues = [...new Set(r.issues)];
    if (issues.length > 0) throw new HttpsError("failed-precondition", issues.join(" "));

    const fee = r.entryFee || 0;
    const userRef = db.collection("users").doc(uid);
    const regRef = r.tRef.collection("registrations").doc(r.regId);
    const logoUrl = r.team ? r.team.logoUrl || null : null;
    const teamName = r.team ? r.team.name || "Team" : (r.roster[0].nickname || r.roster[0].name);
    tx.set(regRef, {
      teamId: r.regId,
      teamName,
      logoUrl,
      type: r.solo ? "solo" : "team",
      captainUid: uid,
      memberUids: r.memberUids,
      status: "approved",
      paymentStatus: fee > 0 ? "paid" : "unpaid",
      entryFee: fee,
      checkedIn: false,
      registeredAt: FieldValue.serverTimestamp(),
    });
    tx.set(regRef.collection("private").doc("roster"), { members: r.roster });
    tx.update(r.tRef, { currentParticipants: FieldValue.increment(1) });
    if (fee > 0) {
      // Take the money and write the ledger entry together with the registration.
      tx.set(userRef, { walletBalance: FieldValue.increment(-fee) }, { merge: true });
      tx.set(userRef.collection("transactions").doc(), {
        type: "entryFee", amount: fee, status: "completed",
        description: `Entry fee: ${r.tournament.name || "Tournament"}`,
        tournamentId: r.tRef.id, registrationId: r.regId,
        createdAt: FieldValue.serverTimestamp(),
      });
    }
    return r.regId;
  });
  return { registrationId: regId };
});

// Rebuilds a registration's roster from every player's CURRENT profile, so a
// teammate who added their Free Fire UID after registration shows up.
// Callable by the person who registered, or an admin.
exports.refreshRoster = onCall({ region: REGION }, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Please sign in again.");
  const { tournamentId, registrationId } = request.data || {};
  if (typeof tournamentId !== "string" || typeof registrationId !== "string") {
    throw new HttpsError("invalid-argument", "Bad request.");
  }
  const db = getFirestore();
  const regRef = db.collection("tournaments").doc(tournamentId).collection("registrations").doc(registrationId);
  const snap = await regRef.get();
  if (!snap.exists) throw new HttpsError("not-found", "Registration not found.");
  const reg = snap.data();

  const tok = request.auth.token;
  const isAdmin =
    tok.admin === true ||
    (typeof tok.email === "string" && tok.email.toLowerCase() === ADMIN_EMAIL.toLowerCase() && tok.email_verified === true);
  if (reg.captainUid !== request.auth.uid && !isAdmin) {
    throw new HttpsError("permission-denied", "Only the person who registered can refresh the players.");
  }

  const memberUids = Array.isArray(reg.memberUids) ? reg.memberUids : [];
  const userSnaps = await Promise.all(memberUids.map((m) => db.collection("users").doc(m).get()));
  const members = userSnaps.map((s, i) => {
    const u = s.exists ? s.data() : {};
    const nickname = String(u.nickname || "").trim();
    const name = String(u.fullName || u.name || nickname || "Player");
    return { uid: memberUids[i], name, nickname, freeFireUid: String(u.freeFireUid || "").trim() };
  });
  await regRef.collection("private").doc("roster").set({ members });
  return { updated: members.length, missing: members.filter((m) => !m.freeFireUid).length };
});

exports.cancelRegistration = onCall({ region: REGION }, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Please sign in again.");
  const { tournamentId, registrationId } = request.data || {};
  if (typeof tournamentId !== "string" || typeof registrationId !== "string") {
    throw new HttpsError("invalid-argument", "Bad request.");
  }
  const db = getFirestore();
  const tRef = db.collection("tournaments").doc(tournamentId);
  const regRef = tRef.collection("registrations").doc(registrationId);

  await db.runTransaction(async (tx) => {
    const [tSnap, rSnap] = await Promise.all([tx.get(tRef), tx.get(regRef)]);
    if (!tSnap.exists || !rSnap.exists) throw new HttpsError("not-found", "Registration not found.");
    const t = tSnap.data();
    const reg = rSnap.data();
    if (reg.captainUid !== request.auth.uid) {
      throw new HttpsError("permission-denied", "Only the person who registered can cancel.");
    }
    if (!ACTIVE.includes(reg.status || "approved")) {
      throw new HttpsError("failed-precondition", "This entry is already cancelled or rejected.");
    }
    if ((t.status || "upcoming") !== "upcoming" || Date.now() >= cancelDeadlineMs(t)) {
      throw new HttpsError("failed-precondition", "It is too late to cancel this registration.");
    }
    const paidFee = reg.paymentStatus === "paid" ? Number(reg.entryFee) || 0 : 0;
    tx.update(regRef, {
      status: "cancelled",
      statusReason: "Cancelled by the player.",
      cancelledAt: FieldValue.serverTimestamp(),
      ...(paidFee > 0 ? { paymentStatus: "refunded" } : {}),
    });
    tx.update(tRef, { currentParticipants: FieldValue.increment(-1) });
    if (paidFee > 0) {
      // Give the entry fee back to whoever paid it.
      const payerRef = db.collection("users").doc(reg.captainUid);
      tx.set(payerRef, { walletBalance: FieldValue.increment(paidFee) }, { merge: true });
      tx.set(payerRef.collection("transactions").doc(), {
        type: "refund", amount: paidFee, status: "completed",
        description: `Entry fee refund: ${t.name || "Tournament"}`,
        tournamentId: tRef.id, registrationId: regRef.id,
        createdAt: FieldValue.serverTimestamp(),
      });
    }
  });
  return "ok";
});

exports.deleteTournament = onCall({ region: REGION }, async (request) => {
  requireAdmin(request);
  const { tournamentId } = request.data || {};
  if (typeof tournamentId !== "string" || !tournamentId) {
    throw new HttpsError("invalid-argument", "Bad request.");
  }
  const db = getFirestore();
  const matches = await db.collection("matches").where("tournamentId", "==", tournamentId).get();
  for (const m of matches.docs) await db.recursiveDelete(m.ref);
  // Removes the tournament, its registrations and their private rosters.
  await db.recursiveDelete(db.collection("tournaments").doc(tournamentId));
  return "ok";
});