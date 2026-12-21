import 'package:ive_moved/models.dart';

export 'package:ive_moved/models.dart' show ChangeChannel, changeChannelFromWire;

/// Where [AccountItem.changeChannel] came from. Stronger sources win.
const changeChannelSourceCatalog = 'catalog';
const changeChannelSourcePlaybook = 'playbook';
const changeChannelSourceResearch = 'research';
const changeChannelSourceUser = 'user';

const _sourceRank = {
  '': 0,
  changeChannelSourceCatalog: 1,
  changeChannelSourcePlaybook: 2,
  changeChannelSourceResearch: 3,
  changeChannelSourceUser: 4,
};

class ProviderChangeHint {
  const ProviderChangeHint({
    required this.channel,
    this.supportEmail = '',
    this.path = '',
    this.steps = const [],
    this.source = changeChannelSourceCatalog,
  });

  final ChangeChannel channel;
  final String supportEmail;
  final String path;
  final List<String> steps;
  final String source;
}

/// Consumer sites where the account holder can usually change email in settings.
const _webHosts = {
  'amazon.com',
  'amazon.co.uk',
  'amazon.de',
  'amazon.fr',
  'amazon.ca',
  'amazon.com.au',
  'amazon.es',
  'amazon.it',
  'amazon.co.jp',
  'nytimes.com',
  'cooking.nytimes.com',
  'apple.com',
  'icloud.com',
  'google.com',
  'gmail.com',
  'youtube.com',
  'facebook.com',
  'instagram.com',
  'whatsapp.com',
  'messenger.com',
  'github.com',
  'gitlab.com',
  'bitbucket.org',
  'microsoft.com',
  'live.com',
  'outlook.com',
  'hotmail.com',
  'office.com',
  'xbox.com',
  'netflix.com',
  'spotify.com',
  'twitter.com',
  'x.com',
  'linkedin.com',
  'paypal.com',
  'ebay.com',
  'dropbox.com',
  'box.com',
  'adobe.com',
  'zoom.us',
  'slack.com',
  'discord.com',
  'reddit.com',
  'pinterest.com',
  'tumblr.com',
  'wordpress.com',
  'shopify.com',
  'etsy.com',
  'airbnb.com',
  'uber.com',
  'lyft.com',
  'doordash.com',
  'steamcommunity.com',
  'steampowered.com',
  'playstation.com',
  'nintendo.com',
  'washingtonpost.com',
  'wsj.com',
  'medium.com',
  'substack.com',
  'notion.so',
  'evernote.com',
  'todoist.com',
  'trello.com',
  'atlassian.com',
  'openai.com',
  'anthropic.com',
  'duckduckgo.com',
  'mozilla.org',
  'firefox.com',
  'cloudflare.com',
  'digitalocean.com',
  'heroku.com',
  'vercel.com',
  'netlify.com',
  'figma.com',
  'canva.com',
  'grammarly.com',
  'lastpass.com',
  '1password.com',
  'bitwarden.com',
  'dashlane.com',
  'nordpass.com',
  'proton.me',
  'protonmail.com',
  'fastmail.com',
  'yahoo.com',
  'aol.com',
  'hulu.com',
  'disneyplus.com',
  'primevideo.com',
  'imdb.com',
  'twitch.tv',
  'tiktok.com',
  'snapchat.com',
  'telegram.org',
  'signal.org',
  'zoom.com',
};

/// Hosts that typically cannot change login email in settings — ask support.
/// Values are a public role address when known; empty means guess `support@`.
const _emailHosts = {
  'chase.com': '',
  'bankofamerica.com': '',
  'wellsfargo.com': '',
  'citibank.com': '',
  'citi.com': '',
  'capitalone.com': '',
  'americanexpress.com': '',
  'amex.com': '',
  'hsbc.com': '',
  'barclays.co.uk': '',
  'lloydsbank.com': '',
  'natwest.com': '',
  'santander.co.uk': '',
  'usbank.com': '',
  'pnc.com': '',
  'td.com': '',
  'rbc.com': '',
  'schwab.com': '',
  'fidelity.com': '',
  'vanguard.com': '',
  'geico.com': '',
  'statefarm.com': '',
  'progressive.com': '',
  'allstate.com': '',
  'irs.gov': '',
  'gov.uk': '',
  'usa.gov': '',
};

const _institutionalSuffixes = [
  '.edu',
  '.ac.uk',
  '.gov',
  '.gov.uk',
  '.mil',
  '.gc.ca',
];

const _roleLocals = {
  'support',
  'help',
  'helpdesk',
  'itsupport',
  'ithelp',
  'it',
  'accounts',
  'account',
  'privacy',
  'service',
  'services',
  'contact',
  'customerservice',
  'customer-service',
  'billing',
  'membership',
};

const _blockedLocals = {
  'noreply',
  'no-reply',
  'no.reply',
  'mailer-daemon',
  'notifications',
  'notify',
  'bounce',
  'postmaster',
};

ProviderChangeHint? catalogHintForHost(String host) {
  final key = _catalogKey(host);
  if (key == null) return null;
  if (_webHosts.contains(key)) {
    return const ProviderChangeHint(
      channel: ChangeChannel.web,
      source: changeChannelSourceCatalog,
    );
  }
  if (_emailHosts.containsKey(key)) {
    return ProviderChangeHint(
      channel: ChangeChannel.email,
      supportEmail: _emailHosts[key] ?? '',
      source: changeChannelSourceCatalog,
    );
  }
  if (_isInstitutional(key)) {
    return const ProviderChangeHint(
      channel: ChangeChannel.email,
      source: changeChannelSourceCatalog,
    );
  }
  return null;
}

ChangeChannel? channelFromPlaybookResult(String? result) {
  return switch (result) {
    'support' => ChangeChannel.email,
    'impossible' => ChangeChannel.impossible,
    'changed' || 'bothInboxes' => ChangeChannel.web,
    _ => null,
  };
}

bool pendingProviderRequest(AccountItem account) {
  if (account.changeChannel != ChangeChannel.email) return false;
  if (account.providerNotified) return false;
  return account.outcome == Outcome.unset ||
      account.outcome == Outcome.support;
}

List<AccountItem> pendingProviderAccounts(Iterable<AccountItem> accounts) {
  return [
    for (final account in accounts)
      if (pendingProviderRequest(account)) account,
  ];
}

String guessedSupportEmail(String host) {
  final domain = registrableHost(host.trim().toLowerCase());
  if (domain.isEmpty || !domain.contains('.')) return '';
  return 'support@$domain';
}

/// Role address on the same provider domain. Never the user's own mailbox.
bool supportEmailAllowed({
  required String email,
  required String host,
  required String oldEmail,
  required String newEmail,
  String username = '',
}) {
  final to = email.trim().toLowerCase();
  if (!isEmail(to)) return false;
  if (sameAddress(to, oldEmail) || sameAddress(to, newEmail)) return false;
  if (username.trim().isNotEmpty && sameAddress(to, username)) return false;
  final at = to.indexOf('@');
  final local = to.substring(0, at);
  final domain = to.substring(at + 1);
  if (_blockedLocals.contains(local)) return false;
  if (!_roleLocals.contains(local) &&
      local.contains('.') &&
      !_roleLocals.contains(local.split('.').first)) {
    // first.last looks like a person, not a provider queue.
    return false;
  }
  final accountHost = registrableHost(host.trim().toLowerCase());
  final mailHost = registrableHost(domain);
  if (accountHost.isEmpty || mailHost.isEmpty) return false;
  return mailHost == accountHost ||
      domain == accountHost ||
      domain.endsWith('.$accountHost');
}

String resolvedSupportEmail(
  AccountItem account, {
  required String oldEmail,
  required String newEmail,
}) {
  final stored = account.supportEmail.trim();
  if (stored.isNotEmpty &&
      supportEmailAllowed(
        email: stored,
        host: account.host,
        oldEmail: oldEmail,
        newEmail: newEmail,
        username: account.username,
      )) {
    return stored.toLowerCase();
  }
  final guess = guessedSupportEmail(account.host);
  if (supportEmailAllowed(
    email: guess,
    host: account.host,
    oldEmail: oldEmail,
    newEmail: newEmail,
    username: account.username,
  )) {
    return guess;
  }
  return '';
}

AccountItem applyChangeHint(
  AccountItem account,
  ProviderChangeHint hint, {
  required String oldEmail,
  required String newEmail,
}) {
  if (hint.channel == ChangeChannel.unknown) return account;
  if (!_sourceWins(hint.source, account.changeChannelSource)) return account;
  var support = account.supportEmail;
  if (hint.supportEmail.trim().isNotEmpty &&
      supportEmailAllowed(
        email: hint.supportEmail,
        host: account.host,
        oldEmail: oldEmail,
        newEmail: newEmail,
        username: account.username,
      )) {
    support = hint.supportEmail.trim().toLowerCase();
  } else if (hint.channel == ChangeChannel.email && support.trim().isEmpty) {
    support = guessedSupportEmail(account.host);
  }
  var path = account.path;
  var steps = account.steps;
  if (account.path.trim().isEmpty && hint.path.trim().isNotEmpty) {
    path = hint.path.trim();
  }
  if (account.steps.isEmpty && hint.steps.isNotEmpty) {
    steps = hint.steps;
  }
  return account.copyWith(
    changeChannel: hint.channel,
    supportEmail: support,
    changeChannelSource: hint.source,
    path: path,
    steps: steps,
  );
}

List<AccountItem> applyCatalogHints(
  Iterable<AccountItem> accounts, {
  required String oldEmail,
  required String newEmail,
}) {
  return [
    for (final account in accounts)
      _applyCatalogIfNeeded(account, oldEmail: oldEmail, newEmail: newEmail),
  ];
}

AccountItem applyCatalogIfNeeded(
  AccountItem account, {
  required String oldEmail,
  required String newEmail,
}) {
  return _applyCatalogIfNeeded(account, oldEmail: oldEmail, newEmail: newEmail);
}

AccountItem _applyCatalogIfNeeded(
  AccountItem account, {
  required String oldEmail,
  required String newEmail,
}) {
  if (account.changeChannel != ChangeChannel.unknown &&
      account.changeChannelSource.isNotEmpty) {
    return account;
  }
  final hint = catalogHintForHost(account.host);
  if (hint == null) return account;
  return applyChangeHint(
    account,
    hint,
    oldEmail: oldEmail,
    newEmail: newEmail,
  );
}

List<String> uniqueHostsNeedingResearch(Iterable<AccountItem> accounts) {
  final seen = <String>{};
  final out = <String>[];
  for (final account in accounts) {
    if (account.changeChannel != ChangeChannel.unknown) continue;
    final host = account.host.trim().toLowerCase();
    if (host.isEmpty || host.contains('@') || !seen.add(host)) continue;
    out.add(host);
  }
  return out;
}

bool _sourceWins(String incoming, String existing) {
  final next = _sourceRank[incoming] ?? 0;
  final prev = _sourceRank[existing] ?? 0;
  return next >= prev;
}

String? _catalogKey(String host) {
  final raw = host.trim().toLowerCase();
  if (raw.isEmpty || raw.contains('@')) return null;
  if (_webHosts.contains(raw) || _emailHosts.containsKey(raw)) return raw;
  final registered = registrableHost(raw);
  if (_webHosts.contains(registered) || _emailHosts.containsKey(registered)) {
    return registered;
  }
  if (_isInstitutional(registered) || _isInstitutional(raw)) {
    return registered.isEmpty ? raw : registered;
  }
  return registered.isEmpty ? raw : registered;
}

bool _isInstitutional(String host) {
  final value = host.toLowerCase();
  for (final suffix in _institutionalSuffixes) {
    if (value == suffix.substring(1) || value.endsWith(suffix)) return true;
  }
  return false;
}
