/// In-app legal text.
///
/// DRAFT: written from what the app does today (free tournaments, Firebase).
/// Have it reviewed by a qualified professional before release.
class LegalSection {
  const LegalSection(this.heading, this.body);

  final String heading;
  final String body;
}

const kLegalLastUpdated = 'October 2026';

const kTermsSections = <LegalSection>[
  LegalSection(
    '1. Using EsportPlay',
    'EsportPlay lets you join Free Fire MAX tournaments, form teams, follow results and track your '
        'progress. By creating an account or using the app you agree to these terms. You must give '
        'accurate information and keep your login details private. You are responsible for '
        'activity on your account.',
  ),
  LegalSection(
    '2. Eligibility',
    'You must be old enough to enter into a binding agreement where you live and eligible to '
        'take part in the tournaments you join. We may ask you to confirm your details, and we may '
        'refuse or remove accounts that do not meet these requirements.',
  ),
  LegalSection(
    '3. Fair play',
    'Cheating, hacking, account sharing, match fixing, abusive behaviour and false reports are '
        'not allowed. Organizers can disqualify players or teams, withhold prizes and suspend '
        'accounts that break the rules. You can appeal a decision from Help & Support.',
  ),
  LegalSection(
    '4. Tournaments and results',
    'Entry requirements, schedules, prize pools and scoring rules are shown on each tournament. '
        'Results are entered and published by organizers and are final once published, subject to '
        'the appeals process.',
  ),
  LegalSection(
    '5. Free to join',
    'Every tournament on EsportPlay is free to join. The app does not charge entry fees and '
        'does not hold money on your behalf. Any prize arrangements are described on each '
        'tournament.',
  ),
  LegalSection(
    '6. Your content',
    'Names, team names, chat messages, reports and support messages you submit must be lawful '
        'and respectful. You allow us to display them inside the app as needed to run the service.',
  ),
  LegalSection(
    '7. Suspension and deletion',
    'We may suspend or close accounts that break these terms. You can ask us to delete your '
        'account from Settings.',
  ),
  LegalSection(
    '8. Availability and liability',
    'We work to keep the app running but cannot promise it will always be available or '
        'error-free. To the extent the law allows, we are not liable for indirect losses, or for '
        'problems caused by the game itself, your device or your network.',
  ),
  LegalSection(
    '9. Changes and contact',
    'We may update these terms; continuing to use the app after a change means you accept it. '
        'Questions? Use Help & Support in the app.',
  ),
];

const kPrivacySections = <LegalSection>[
  LegalSection(
    '1. What we collect',
    'Account details (name, email or phone number, sign-in method), your in-game profile '
        '(nickname, Free Fire UID, in-game role, photo), team memberships and tournament '
        'registrations, match results and stats, '
        'support tickets, reports and appeals, notification settings, and a device token so we '
        'can send push notifications.',
  ),
  LegalSection(
    '2. How we use it',
    'To run tournaments and leaderboards, keep '
        'the platform fair, answer support requests, send the notifications you allow, and '
        'protect against fraud and abuse.',
  ),
  LegalSection(
    '3. Who sees what',
    'Other players can see your nickname and team. Your stats and Free Fire UID are visible '
        'according to your Privacy settings. Organizers and admins can see registration, '
        'results and support information needed to run and moderate tournaments.',
  ),
  LegalSection(
    '4. Service providers',
    'We use Google Firebase (sign-in, database, storage, messaging and cloud functions). They '
        'process data on our behalf to provide '
        'those services.',
  ),
  LegalSection(
    '5. Keeping your data',
    'We keep your data while your account is active. After an approved deletion request we '
        'remove your profile and personal details, but may keep payment and tournament records '
        'where we are required to, or need them to resolve disputes.',
  ),
  LegalSection(
    '6. Your choices',
    'You can edit your profile, change your notification and privacy settings, and request '
        'deletion of your account from Settings. To ask about your data, contact us through '
        'Help & Support.',
  ),
  LegalSection(
    '7. Security',
    'Access to data is restricted and transmitted over secure connections. No system is '
        'perfectly secure, so please use a strong, unique password.',
  ),
  LegalSection(
    '8. Changes',
    'We may update this policy. Material changes will be announced in the app.',
  ),
];