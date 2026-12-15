import '../../core/config/app_config.dart';

enum Plan { free, premium, pro, personal }

/// Feature gates. Defaults here are only the fallback; the server-verified
/// entitlement (Supabase `entitlements` table, written by the billing webhook
/// after Play/App Store receipt validation) overrides them.
enum Feature {
  unlimitedScans,
  ocrExport,
  pdfPassword,
  removeExportBranding,
  advancedFilters,
  signatures,
  watermarkTemplates,
  cloudBackup,
  aiAssistant,
  officeConversion,
  teamFolders,
}

class Entitlements {
  const Entitlements({
    required this.plan,
    this.cloudQuotaBytes = 0,
    this.aiMonthlyCredits = 0,
    this.serverFeatures,
  });

  factory Entitlements.forBuild() => Entitlements(plan: _planFromEdition(AppConfig.edition));

  final Plan plan;
  final int cloudQuotaBytes;
  final int aiMonthlyCredits;

  /// When present (signed-in user), the server's list is authoritative.
  final Set<Feature>? serverFeatures;

  static Plan _planFromEdition(String e) => Plan.values.asNameMap()[e] ?? Plan.free;

  /// Features that run entirely on the device. The personal edition unlocks
  /// all of them. Cloud/AI features still need a backend and its own costs,
  /// so they are never unlocked by the build flag alone.
  static const localFeatures = {
    Feature.unlimitedScans,
    Feature.ocrExport,
    Feature.pdfPassword,
    Feature.removeExportBranding,
    Feature.advancedFilters,
    Feature.signatures,
    Feature.watermarkTemplates,
  };

  static const _planDefaults = <Plan, Set<Feature>>{
    // Free is generous: no forced watermark, password PDFs included.
    Plan.free: {Feature.unlimitedScans, Feature.pdfPassword, Feature.removeExportBranding, Feature.signatures},
    Plan.premium: {...localFeatures, Feature.cloudBackup, Feature.officeConversion},
    Plan.pro: {...localFeatures, Feature.cloudBackup, Feature.officeConversion, Feature.aiAssistant, Feature.teamFolders},
    Plan.personal: localFeatures,
  };

  bool has(Feature f) {
    if (serverFeatures != null) return serverFeatures!.contains(f) || (plan == Plan.personal && localFeatures.contains(f));
    return _planDefaults[plan]!.contains(f);
  }
}
