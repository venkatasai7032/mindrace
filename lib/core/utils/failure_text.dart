import '../../l10n/generated/app_localizations.dart';
import '../errors/app_failure.dart';

/// One place that turns any thrown object into a sentence a parent can act on.
extension FailureText on AppLocalizations {
  String failureText(Object error) {
    final AppFailure failure =
        error is AppFailure ? error : AppFailure.unknown(error);
    return switch (failure.kind) {
      FailureKind.network => errNetwork,
      FailureKind.invalidCredentials => errInvalidCredentials,
      FailureKind.emailAlreadyInUse => errEmailInUse,
      FailureKind.weakPassword => errWeakPassword,
      FailureKind.tooManyRequests => errTooManyRequests,
      FailureKind.permissionDenied => errPermissionDenied,
      FailureKind.userDisabled => errUserDisabled,
      FailureKind.unknown => errGeneric,
    };
  }
}
