/// Bring-your-own-key providers. OpenAI-compatible share one wire shape.
enum AiProviderKind {
  openaiCompatible,
  anthropic,
  gemini,
}

class AiProvider {
  const AiProvider({
    required this.id,
    required this.label,
    required this.kind,
    required this.defaultBaseUrl,
    required this.defaultModel,
    this.signupUrl,
  });

  final String id;
  final String label;
  final AiProviderKind kind;
  final String defaultBaseUrl;
  final String defaultModel;

  /// Optional account-creation URL (affiliate query allowed). Null = BYOK only.
  final String? signupUrl;
}

/// CometAPI console (login / create account), not the marketing homepage.
/// Tolt `ref=spencer` must stay on this first URL.
const cometApiSignupUrl = 'https://www.cometapi.com/console/?ref=spencer';

const aiProviders = <AiProvider>[
  AiProvider(
    id: 'openai',
    label: 'OpenAI',
    kind: AiProviderKind.openaiCompatible,
    defaultBaseUrl: 'https://api.openai.com/v1',
    defaultModel: 'gpt-4o-mini',
  ),
  AiProvider(
    id: 'xai',
    label: 'xAI',
    kind: AiProviderKind.openaiCompatible,
    defaultBaseUrl: 'https://api.x.ai/v1',
    defaultModel: 'grok-2-latest',
  ),
  AiProvider(
    id: 'groq',
    label: 'Groq',
    kind: AiProviderKind.openaiCompatible,
    defaultBaseUrl: 'https://api.groq.com/openai/v1',
    defaultModel: 'llama-3.3-70b-versatile',
  ),
  AiProvider(
    id: 'mistral',
    label: 'Mistral',
    kind: AiProviderKind.openaiCompatible,
    defaultBaseUrl: 'https://api.mistral.ai/v1',
    defaultModel: 'mistral-small-latest',
  ),
  AiProvider(
    id: 'deepseek',
    label: 'DeepSeek',
    kind: AiProviderKind.openaiCompatible,
    defaultBaseUrl: 'https://api.deepseek.com/v1',
    defaultModel: 'deepseek-chat',
  ),
  AiProvider(
    id: 'openrouter',
    label: 'OpenRouter',
    kind: AiProviderKind.openaiCompatible,
    defaultBaseUrl: 'https://openrouter.ai/api/v1',
    defaultModel: 'openai/gpt-4o-mini',
  ),
  AiProvider(
    id: 'cometapi',
    label: 'CometAPI',
    kind: AiProviderKind.openaiCompatible,
    defaultBaseUrl: 'https://api.cometapi.com/v1',
    defaultModel: 'gpt-4o-mini',
    signupUrl: cometApiSignupUrl,
  ),
  AiProvider(
    id: 'together',
    label: 'Together',
    kind: AiProviderKind.openaiCompatible,
    defaultBaseUrl: 'https://api.together.xyz/v1',
    defaultModel: 'meta-llama/Meta-Llama-3.1-70B-Instruct-Turbo',
  ),
  AiProvider(
    id: 'fireworks',
    label: 'Fireworks',
    kind: AiProviderKind.openaiCompatible,
    defaultBaseUrl: 'https://api.fireworks.ai/inference/v1',
    defaultModel: 'accounts/fireworks/models/llama-v3p1-70b-instruct',
  ),
  AiProvider(
    id: 'perplexity',
    label: 'Perplexity',
    kind: AiProviderKind.openaiCompatible,
    defaultBaseUrl: 'https://api.perplexity.ai/orchestrator/v1',
    defaultModel: 'sonar',
  ),
  AiProvider(
    id: 'azure',
    label: 'Azure OpenAI',
    kind: AiProviderKind.openaiCompatible,
    defaultBaseUrl: '',
    defaultModel: 'gpt-4o-mini',
  ),
  AiProvider(
    id: 'custom',
    label: 'Custom (OpenAI-compatible)',
    kind: AiProviderKind.openaiCompatible,
    defaultBaseUrl: '',
    defaultModel: 'gpt-4o-mini',
  ),
  AiProvider(
    id: 'anthropic',
    label: 'Anthropic',
    kind: AiProviderKind.anthropic,
    defaultBaseUrl: 'https://api.anthropic.com',
    defaultModel: 'claude-3-5-haiku-latest',
  ),
  AiProvider(
    id: 'gemini',
    label: 'Google Gemini',
    kind: AiProviderKind.gemini,
    defaultBaseUrl: 'https://generativelanguage.googleapis.com/v1beta',
    defaultModel: 'gemini-2.0-flash',
  ),
];

AiProvider providerById(String id) {
  for (final provider in aiProviders) {
    if (provider.id == id) return provider;
  }
  return aiProviders.first;
}
