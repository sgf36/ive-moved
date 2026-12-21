/// An AI suggestion is held in memory until the user approves it.
class AiSuggestion {
  const AiSuggestion({
    required this.path,
    required this.steps,
    this.summary = '',
    this.channel = '',
    this.supportEmail = '',
  });

  final String path;
  final List<String> steps;
  final String summary;
  final String channel;
  final String supportEmail;

  Map<String, Object?> toJson() => {
        'path': path,
        'steps': steps,
        'summary': summary,
        if (channel.isNotEmpty) 'channel': channel,
        if (supportEmail.isNotEmpty) 'supportEmail': supportEmail,
      };

  factory AiSuggestion.fromJson(Map<String, Object?> json) {
    final rawSteps = json['steps'];
    return AiSuggestion(
      path: json['path'] as String? ?? '',
      steps: rawSteps is List
          ? rawSteps.map((step) => step.toString()).toList()
          : const [],
      summary: json['summary'] as String? ?? '',
      channel: json['channel'] as String? ?? '',
      supportEmail: json['supportEmail'] as String? ?? '',
    );
  }
}
