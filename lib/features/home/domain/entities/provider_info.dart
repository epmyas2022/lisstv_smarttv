class ProviderInfo {
  const ProviderInfo({
    required this.id,
    required this.name,
    required this.enabled,
    this.disabledReason,
    required this.supportsMovies,
    required this.supportsSeries,
  });

  final String id;
  final String name;
  final bool enabled;
  final String? disabledReason;
  final bool supportsMovies;
  final bool supportsSeries;

  factory ProviderInfo.fromJson(Map<String, dynamic> json) {
    return ProviderInfo(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      enabled: json['enabled'] == true,
      disabledReason: json['disabledReason'] as String?,
      supportsMovies: json['supportsMovies'] != false,
      supportsSeries: json['supportsSeries'] != false,
    );
  }
}

class ProvidersResult {
  const ProvidersResult({
    required this.activeProvider,
    required this.providers,
  });

  final String activeProvider;
  final List<ProviderInfo> providers;
}
