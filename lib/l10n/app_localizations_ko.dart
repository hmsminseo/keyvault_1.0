// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get welcomeBody => '보관함은 이 기기에 있습니다. 새로 만들거나 암호화된 백업을 가져오세요.';

  @override
  String get welcomeLocal => '이 기기에만 보관';

  @override
  String get welcomeEncrypt => '강력한 암호화';

  @override
  String get welcomePrivate => '추적 없음';

  @override
  String get welcomeNew => '새로 시작';

  @override
  String get welcomeExisting => '기존 금고 가져오기';

  @override
  String get restoreTitle => '금고 복원';

  @override
  String get restoreFile => '암호화된 백업 파일에서 복원';

  @override
  String get restoreFileHelp => '이 앱에서 내보낸 백업을 고른 다음, 그 백업의 마스터 비밀번호를 입력하세요.';

  @override
  String get restoreDrive => 'Google Drive';

  @override
  String get restoreWifi => '다른 기기에서 Wi-Fi로';

  @override
  String get comingSoon => '준비 중';

  @override
  String get restorePassword => '되돌리기';

  @override
  String get restoreButton => '복원';

  @override
  String get createVaultTitle => '보관함 만들기';

  @override
  String get createVaultBody =>
      '보관함은 이 기기에만 있습니다. 마스터 비밀번호는 저장되지 않고 어디에도 전송되지 않습니다.';

  @override
  String get masterPassword => '마스터 비밀번호';

  @override
  String get confirmPassword => '마스터 비밀번호 확인';

  @override
  String get passwordsDoNotMatch => '비밀번호가 일치하지 않습니다.';

  @override
  String passwordTooShort(int min) {
    return '$min자 이상 입력하세요.';
  }

  @override
  String get createVaultButton => '보관함 만들기';

  @override
  String get strengthEmpty => '비밀번호를 입력하세요';

  @override
  String get strengthWeak => '약함';

  @override
  String get strengthFair => '보통';

  @override
  String get strengthGood => '좋음';

  @override
  String get strengthStrong => '강함';

  @override
  String get unlockTitle => '잠금 해제';

  @override
  String get unlockBody => '이 보관함의 마스터 비밀번호를 입력하세요.';

  @override
  String get unlockButton => '잠금 해제';

  @override
  String get biometricUnlock => '생체 인증으로 열기';

  @override
  String get wrongPassword => '마스터 비밀번호가 올바르지 않습니다.';

  @override
  String lockedOut(int seconds) {
    return '$seconds초 후에 다시 시도하세요.';
  }

  @override
  String get damagedVault => '보관함 파일이 손상되었습니다.';

  @override
  String get tamperedVault => '보관함 파일의 무결성 검사에 실패했습니다.';

  @override
  String get unsupportedVersion => '더 새 버전이 만든 보관함입니다.';

  @override
  String get genericError => '작업을 완료하지 못했습니다.';

  @override
  String get logins => '로그인';

  @override
  String get generator => '생성기';

  @override
  String get settings => '설정';

  @override
  String get searchLabel => '검색';

  @override
  String get searchHint => '제목, 사용자 이름, 비밀번호, 주소, 메모';

  @override
  String get noLogins => '저장된 로그인이 없습니다';

  @override
  String get noMatches => '일치하는 로그인이 없습니다';

  @override
  String get addLogin => '로그인 추가';

  @override
  String get editLogin => '로그인 편집';

  @override
  String get deleteLogin => '삭제';

  @override
  String get deleteTitle => '이 로그인을 삭제할까요?';

  @override
  String get deleteBody => '목록에서 바로 사라집니다. 나중에 다른 기기에 삭제를 알리도록 삭제 기록은 남습니다.';

  @override
  String get cancel => '취소';

  @override
  String get save => '저장';

  @override
  String get fieldTitle => '제목';

  @override
  String get username => '사용자 이름';

  @override
  String get password => '비밀번호';

  @override
  String get url => '주소';

  @override
  String get notes => '메모';

  @override
  String get totpSecret => 'TOTP 비밀 키';

  @override
  String get showPassword => '비밀번호 표시';

  @override
  String get showField => '보기';

  @override
  String get hideField => '숨기기';

  @override
  String get hidePassword => '비밀번호 숨기기';

  @override
  String get copyUsername => '사용자 이름 복사';

  @override
  String get copyPassword => '비밀번호 복사';

  @override
  String get copied => '복사됨, 30초 후 지워집니다';

  @override
  String get totpCode => '인증 코드';

  @override
  String totpRemaining(int seconds) {
    return '$seconds초 남음';
  }

  @override
  String get passwordMode => '비밀번호';

  @override
  String get passphraseMode => '암호문';

  @override
  String get lengthLabel => '길이';

  @override
  String get wordCount => '단어 수';

  @override
  String get lowercase => '소문자';

  @override
  String get uppercase => '대문자';

  @override
  String get digits => '숫자';

  @override
  String get symbols => '기호';

  @override
  String get excludeAmbiguous => '헷갈리는 문자 제외';

  @override
  String get separator => '구분 기호';

  @override
  String get generate => '생성';

  @override
  String get generatePassword => '비밀번호 생성';

  @override
  String get generatorOptions => '생성기 옵션';

  @override
  String get hideGeneratorOptions => '생성기 옵션 숨기기';

  @override
  String get regenerate => '다시 생성';

  @override
  String get generatorNeedsSet => '문자 종류를 하나 이상 선택하세요.';

  @override
  String get generatedValue => '생성된 값';

  @override
  String get useInNewLogin => '새 로그인에 사용';

  @override
  String get autoLock => '자동 잠금';

  @override
  String get autoLockHelp => '이 시간 동안 입력이 없으면 잠급니다. 앱을 벗어나면 항상 잠급니다.';

  @override
  String get seconds30 => '30초';

  @override
  String get minute1 => '1분';

  @override
  String get minutes5 => '5분';

  @override
  String get minutes15 => '15분';

  @override
  String get minutes30 => '30분';

  @override
  String get hour1 => '1시간';

  @override
  String get biometric => '생체 인증 잠금 해제';

  @override
  String get biometricHelp => '기본값은 꺼짐입니다. 마스터 비밀번호는 항상 사용할 수 있습니다.';

  @override
  String get biometricUnavailable => '이 기기에서는 생체 인증을 사용할 수 없습니다.';

  @override
  String get language => '언어';

  @override
  String get languageSystem => '시스템 언어';

  @override
  String get languageEnglish => '영어';

  @override
  String get languageKorean => '한국어';

  @override
  String get changeMasterPassword => '마스터 비밀번호 변경';

  @override
  String get newMasterPassword => '새 마스터 비밀번호';

  @override
  String get exportBackup => '암호화된 백업 내보내기';

  @override
  String get importBackup => '암호화된 백업 가져오기';

  @override
  String get importConfirm => '가져오기';

  @override
  String get replace => '바꾸기';

  @override
  String get lockNow => '지금 잠그기';

  @override
  String get sectionSecurity => '보안';

  @override
  String get sectionVault => '보관함';

  @override
  String get sectionGeneral => '일반';

  @override
  String get titleRequired => '제목을 입력하세요.';

  @override
  String get totpInvalid => 'TOTP 비밀 키가 올바르지 않습니다.';

  @override
  String get back => '뒤로';

  @override
  String biometricReason(String appName) {
    return '$appName 잠금을 해제하려면 본인 확인이 필요합니다.';
  }

  @override
  String get loginDetails => '로그인 세부 정보';

  @override
  String get working => '처리 중';

  @override
  String get hasTotp => '일회용 코드 있음';

  @override
  String get allItems => '모든 항목';

  @override
  String get browse => '둘러보기';

  @override
  String get audit => '점검';

  @override
  String get addItem => '항목 추가';

  @override
  String get categories => '분류';

  @override
  String get tags => '태그';

  @override
  String get categoryLogin => '로그인';

  @override
  String get categoryCard => '신용카드';

  @override
  String get categoryIdentity => '신원';

  @override
  String get categoryNote => '메모';

  @override
  String get categoryPassword => '비밀번호';

  @override
  String get categoryMore => '더보기';

  @override
  String get sort => '정렬';

  @override
  String get sortTitle => '제목';

  @override
  String get sortRecent => '최근 변경';

  @override
  String get favoritesFirst => '즐겨찾기 먼저';

  @override
  String get favorite => '즐겨찾기';

  @override
  String get sectionPasswords => '비밀번호';

  @override
  String get sectionWebsites => '웹사이트';

  @override
  String get auditWeak => '취약';

  @override
  String get auditIdentical => '동일';

  @override
  String get auditOld => '오래됨';

  @override
  String get auditCompromised => '유출됨';

  @override
  String get auditBreached => '침해됨';

  @override
  String get auditTotp => '2단계 인증';

  @override
  String get auditExcluded => '점검 제외';

  @override
  String get checkOnlineSoon => '온라인 확인 (준비 중)';

  @override
  String get passwordGenerator => '비밀번호 생성기';

  @override
  String get settingsVaults => '보관함';

  @override
  String get settingsGeneral => '일반';

  @override
  String get settingsSecurity => '보안';

  @override
  String get settingsAutofill => '자동 입력';

  @override
  String get settingsAdvanced => '고급';

  @override
  String get settingsHelp => '도움말';

  @override
  String get settingsAbout => '정보';

  @override
  String get autofillLater => '자동 입력은 이후 버전에서 제공됩니다. 이 빌드는 네트워크를 사용하지 않습니다.';

  @override
  String aboutVersion(String version) {
    return '버전 $version';
  }

  @override
  String get aboutBody => '보관함은 이 기기에 있습니다. 마스터 비밀번호는 저장되지 않습니다.';

  @override
  String get helpBody =>
      '항목은 이 기기에서 암호화됩니다. 취약하고, 재사용되고, 오래된 비밀번호는 오프라인으로 확인합니다. 유출 비밀번호와 침해 확인은 네트워크가 필요하며 이 버전에는 없습니다.';

  @override
  String get theme => '테마';

  @override
  String get themeDark => '어둡게';

  @override
  String get themeLight => '밝게';

  @override
  String get themeSystem => '시스템';

  @override
  String get themeGlass => '리퀴드 글라스';

  @override
  String get themeGlassHelp => '서리 유리 표면입니다. 위의 밝게, 어둡게, 시스템 선택을 따릅니다.';

  @override
  String get reduceTransparency => '투명도 줄이기';

  @override
  String get reduceTransparencyHelp =>
      '유리를 훨씬 더 흐리게 합니다(70%). 배경은 그대로 비칩니다. 목록 행은 흐림 없이 색만 씁니다. 고대비에서도 같습니다.';

  @override
  String get licencesHeading => '라이선스';

  @override
  String get licencesBody =>
      'Pretendard Regular와 Bold는 SIL Open Font License 1.1입니다. EFF 대형 단어 목록은 CC BY 3.0입니다.';

  @override
  String get auditAge => '비밀번호 기간';

  @override
  String get auditAgeHelp => '이 기간보다 오래된 비밀번호를 오래된 항목으로 표시합니다.';

  @override
  String auditAgeDays(int days) {
    return '$days일';
  }

  @override
  String get chooseCategory => '분류 선택';

  @override
  String get noItems => '항목 없음';

  @override
  String get retryBiometric => '생체 인증 다시 시도';

  @override
  String get biometricLockout =>
      '시도가 너무 많아 생체 인증을 껐습니다. 마스터 비밀번호를 입력하세요. 설정에서 다시 켤 수 있습니다.';

  @override
  String get biometricInvalidated =>
      '생체 정보가 바뀌어 생체 인증을 껐습니다. 마스터 비밀번호를 입력하세요. 설정에서 다시 켤 수 있습니다.';

  @override
  String get cardHolder => '카드 명의';

  @override
  String get cardNumber => '카드 번호';

  @override
  String get cardExpiry => '만료';

  @override
  String get cardCvv => '보안 코드';

  @override
  String get noteBody => '메모';

  @override
  String get firstName => '이름';

  @override
  String get lastName => '성';

  @override
  String get email => '이메일';

  @override
  String get phone => '전화';

  @override
  String get address => '주소';

  @override
  String get idNumber => '신분증 번호';

  @override
  String get tagsField => '태그';

  @override
  String get tagsHint => '쉼표로 태그를 구분하세요';

  @override
  String get excludeFromAudit => '점검에서 제외';

  @override
  String get selectItem => '항목을 선택하세요';

  @override
  String get chooseSetting => '설정을 선택하세요';

  @override
  String get details => '세부 정보';

  @override
  String get editItem => '편집';

  @override
  String get thisDevice => '이 기기';

  @override
  String get moreTypesLater => '다른 항목 종류는 나중에 추가할 수 있습니다.';

  @override
  String get phase2Placeholder => '이 버전에는 없습니다.';

  @override
  String get unlockSound => '잠금 해제 소리';

  @override
  String get showItemCounts => '둘러보기에서 개수 표시';

  @override
  String get showSubtitles => '부제 표시';

  @override
  String get changeMasterPasswordHelp => '이 보관함을 여는 비밀번호를 바꿉니다.';

  @override
  String get lockAfter => '잠그기까지';

  @override
  String get lockImmediately => '즉시';

  @override
  String get lockOnLeave => '앱을 벗어나면 잠그기';

  @override
  String get autoLockNote =>
      '자동으로 잠긴 뒤에는 생체 인증으로 열 수 있습니다. 다시 시작하면 마스터 비밀번호가 필요합니다.';

  @override
  String get displayHeading => '표시';

  @override
  String get hideSensitive => '민감한 항목 숨기기';

  @override
  String get clipboardHeading => '클립보드';

  @override
  String get clearClipboard => '클립보드 지우기';

  @override
  String get seconds15 => '15초';

  @override
  String get clipboardNever => '안 함';

  @override
  String get autofillIntro =>
      'Android 자동 입력 설정에서 Keyvault를 고르세요. 채우기는 이 기기에서만 이루어지고, 잠금을 푼 뒤에만 비밀번호를 씁니다.';

  @override
  String get autofillService => 'Android 자동 입력 서비스';

  @override
  String get autofillServiceHelp => 'Android가 다른 앱에서 저장된 로그인을 제안하게 합니다.';

  @override
  String get passkeys => '패스키';

  @override
  String get passkeysHelp => '이 보관함의 패스키로 로그인합니다.';

  @override
  String get autoCopyTotp => '일회용 코드 자동 복사';

  @override
  String get autoCopyTotpHelp => '비밀번호를 복사하면 5초 뒤에 현재 일회용 코드를 복사합니다.';

  @override
  String get autoCopyTotpHelpBody =>
      '이 설정이 켜져 있고 로그인 비밀번호를 복사하면, Keyvault가 먼저 비밀번호를 복사해 붙여넣을 시간을 줍니다. 5초 뒤에 현재 일회용 코드를 복사합니다. 항목을 여는 것만으로는 아무것도 복사하지 않습니다. Android 자동 입력이 일회용 코드가 있는 로그인을 채우면 현재 코드를 바로 복사합니다.';

  @override
  String get passwordCopiedTotpSoon => '비밀번호를 복사했습니다 — 일회용 코드는 5초 뒤에 복사됩니다';

  @override
  String get copyNow => '지금 복사';

  @override
  String get autofillAccessibility => '접근성으로 자동 입력';

  @override
  String get autofillAccessibilityHelp => '시스템 자동 입력 없이 화면을 읽어 로그인을 채웁니다.';

  @override
  String get autofillExactMatch => '웹사이트 주소를 정확히 맞추기';

  @override
  String get autofillExactMatchHelp => '주소가 완전히 같을 때만 로그인을 제안합니다.';

  @override
  String get fillTotpAutomatically => '일회용 코드 자동 입력';

  @override
  String get fillTotpAutomaticallyHelp => '사이트가 코드를 요청하면 현재 코드를 칸에 넣습니다.';

  @override
  String get settingsSync => '클라우드 동기화';

  @override
  String get driveSync => 'Google Drive 동기화';

  @override
  String get driveSyncHelp => '보관함의 암호화된 사본을 Google Drive에 둡니다.';

  @override
  String get wifiSync => '기기 사이 Wi-Fi 동기화';

  @override
  String get wifiSyncHelp => '같은 Wi-Fi의 다른 기기로 보관함을 보냅니다.';

  @override
  String get driveRestore => 'Google Drive에서 복원';

  @override
  String get driveRestoreHelp => 'Google Drive에 저장된 보관함을 되돌립니다.';

  @override
  String get backup => '백업';

  @override
  String get backupHelp => '암호화된 백업 파일을 만듭니다.';

  @override
  String get sharingKeys => '공유 키';

  @override
  String get sharingKeysHelp => '함께 쓰는 키로 항목을 암호화해, 어떤 앱으로든 안전하게 보냅니다.';

  @override
  String get checkCompromised => '유출된 비밀번호 확인';

  @override
  String get checkCompromisedHelp => '비밀번호가 알려진 유출에 있는지 확인합니다.';

  @override
  String get desktopApp => '데스크톱 앱';

  @override
  String get desktopAppHelp => '컴퓨터에서 이 보관함을 엽니다.';

  @override
  String get browserExtension => '브라우저 확장';

  @override
  String get browserExtensionHelp => '브라우저에서 로그인을 채웁니다.';

  @override
  String get allowScreenshots => '스크린샷 허용';

  @override
  String get eraseEverything => '모두 지우기';

  @override
  String get eraseConfirmTitle => '모두 지울까요?';

  @override
  String get eraseConfirmBody => '이 기기의 보관함을 삭제합니다. 확인하려면 마스터 비밀번호를 입력하세요.';

  @override
  String get erasePassword => '마스터 비밀번호';

  @override
  String get eraseAction => '지우기';

  @override
  String get releaseNotes => '릴리스 노트';

  @override
  String get releaseNotesBody =>
      '리퀴드 글라스, 투명도를 줄였을 때의 더 강한 서리, 그리고 이 설정 화면입니다.';

  @override
  String get openSourceLicences => '오픈 소스 라이선스';

  @override
  String get privacyPolicy => '개인정보 처리방침';

  @override
  String get privacyPolicyBody =>
      '보관함과 이 설정은 기기에만 있습니다. Keyvault는 직접 시작한 경우에만 네트워크 요청을 합니다. 선택 사항인 Have I Been Pwned 유출 확인은 비밀번호 SHA-1 해시의 앞 다섯 글자만 HTTPS로 보내며(k-익명성), 나머지는 이 기기에서 비교합니다. 선택 사항인 클라우드 동기화를 켜면 Google Drive, Dropbox, WebDAV 또는 S3 호환 저장소와 종단 간 암호화된 보관함 데이터를 동기화합니다. 평문 비밀번호와 분석 데이터는 절대 보내지 않습니다.';

  @override
  String get termsOfUse => '이용 약관';

  @override
  String get termsBody =>
      '이것은 기기에만 있는 비밀번호 관리자입니다. 마스터 비밀번호는 직접 보관합니다. 계정과 복구 서비스는 없습니다.';

  @override
  String get sharingMineTitle => '내 공유 키';

  @override
  String get sharingFingerprint => '지문';

  @override
  String get sharingWords => '소리 내어 읽을 단어 여섯 개';

  @override
  String get sharingExport => '파일로 내보내기';

  @override
  String get sharingAddContact => '연락처 추가';

  @override
  String get sharingScan => 'QR 스캔';

  @override
  String get sharingImportFile => '파일 열기';

  @override
  String get sharingName => '이름';

  @override
  String get sharingMarkVerified => '확인됨으로 표시';

  @override
  String get sharingVerified => '확인됨';

  @override
  String get sharingNotVerified => '확인 안 됨';

  @override
  String get sharingUnverifiedWarning =>
      '이 연락처는 확인되지 않았습니다. 공유하기 전에 직접 지문을 비교하세요.';

  @override
  String get sharingCopyWarning => '상대는 사본을 갖습니다. 되돌릴 수 없고, 이후 변경은 전달되지 않습니다.';

  @override
  String get sharingOmitTotp => '일회용 코드는 빼기';

  @override
  String get sharingOmitTotpHelp => '코드는 자주 바뀌므로 공유에 넣지 않습니다.';

  @override
  String get sharingShareItem => '항목 공유';

  @override
  String get sharingImportItem => '공유 항목 가져오기';

  @override
  String get sharingTooBig => '이 항목은 QR 코드에 담기엔 너무 큽니다. 파일로 저장하세요.';

  @override
  String get sharingSaveFile => '파일로 저장';

  @override
  String get sharingSender => '보낸 사람';

  @override
  String get sharingUnknownSender => '알 수 없는 보낸 사람';

  @override
  String get sharingAddToVault => '보관함에 추가';

  @override
  String get sharingAlreadyImported => '이 공유는 이미 보관함에 있습니다.';

  @override
  String get sharingCompare => '확인됨으로 표시하기 전에 이 지문을 직접 비교하세요.';

  @override
  String get sharingContacts => '연락처';

  @override
  String get sharingChooseItem => '항목 선택';

  @override
  String get sharingChooseContact => '연락처 선택';

  @override
  String get sharingCreateShare => '공유 만들기';

  @override
  String get sharingEmptyKey => 'QR 코드를 스캔하거나 키 파일을 여세요.';

  @override
  String get sharingEmptyShare => 'QR 코드를 스캔하거나 공유 파일을 여세요.';

  @override
  String get sharingCouldNotRead => '이 파일을 읽을 수 없습니다.';

  @override
  String get sharingNoContacts => '아직 연락처가 없습니다.';

  @override
  String get sharingNoItems => '공유할 항목이 없습니다.';

  @override
  String get sharingConfirmBody => '키나 항목이 보관함을 떠나기 전에 본인인지 확인하세요.';

  @override
  String get sharingExpired => '이 공유는 만료되었습니다. 보낸 사람에게 새로 요청하세요.';

  @override
  String get sharingNotYetValid =>
      '이 공유의 시각이 너무 미래입니다. 시계를 확인하거나 보낸 사람에게 새로 요청하세요.';

  @override
  String get sharingUnverifiedImport =>
      '이 보낸 사람은 확인되지 않았습니다. 가져오기 전에 이 단어 여섯 개를 함께 읽으세요.';

  @override
  String get passwordRepeated => '이 비밀번호는 같은 문자를 반복합니다. 더 길게 섞어 보세요.';

  @override
  String get passwordWeakScore => '이 비밀번호는 맞히기 쉽습니다. 더 긴 문장이 깨기 어렵습니다.';

  @override
  String get breachedPassword => '이 비밀번호는 알려진 유출에 있습니다. 다른 비밀번호를 고르세요.';

  @override
  String get breachUnavailable => '유출 확인에 연결하지 못했습니다. 다시 시도하거나, 확인 없이 계속하세요.';

  @override
  String get breachOfferTitle => '알려진 유출을 확인할까요?';

  @override
  String get breachOfferBody =>
      '이 비밀번호가 유출에 있었는지 Have I Been Pwned에 물어볼 수 있습니다. 해시의 앞 다섯 글자만 HTTPS로 보내집니다. 확인을 고르기 전에는 아무것도 보내지 않습니다.';

  @override
  String get breachCheck => '확인';

  @override
  String get breachNotNow => '지금은 안 함';

  @override
  String get breachResultsTitle => '알려진 유출';

  @override
  String get breachResultsNone => '저장된 비밀번호 중 알려진 유출에 있는 것은 없습니다.';

  @override
  String breachResultsCount(int count) {
    return '저장된 비밀번호 $count개가 알려진 유출에 있습니다.';
  }

  @override
  String get keystoreTitle => '키 저장소';

  @override
  String get keystoreStrongbox => 'StrongBox';

  @override
  String get keystoreTee => '하드웨어(TEE)';

  @override
  String get keystoreUnknown => '이 기기가 보고하지 않음';

  @override
  String get keystoreHelp => '이 기기가 키를 보관하는 곳입니다. 읽기 전용입니다.';

  @override
  String get tamperTitle => '이 Keyvault 사본이 바뀌었을 수 있습니다';

  @override
  String get tamperCert => '앱 서명이 출시 빌드와 다릅니다.';

  @override
  String get tamperRoot => '이 기기에 루팅 흔적이 있습니다.';

  @override
  String get done => '완료';

  @override
  String get tamperDismiss => '닫기';

  @override
  String get autofillSetService => '자동 입력 서비스로 설정';

  @override
  String get autofillSetServiceHelp => 'Android 목록을 열어 Keyvault를 고릅니다.';

  @override
  String get autofillStatusOff => '꺼짐';

  @override
  String get autofillStatusOn => '켜짐';

  @override
  String get autofillOnboardingTitle => '로그인 채우기에 Keyvault 사용';

  @override
  String get autofillOnboardingBody =>
      'Android 자동 입력 설정에서 Keyvault를 고르세요. 채우기는 이 기기에서만 이루어지고, 잠금을 푼 뒤에만 비밀번호를 씁니다.';

  @override
  String get autofillOnboardingStep => '설정, 비밀번호 및 계정, 자동 입력 서비스 순입니다.';

  @override
  String get autofillUnlockTitle => '채우려면 잠금 해제';

  @override
  String get autofillUnlockBody => '본인인지 확인하세요. 성공할 때까지 보관함의 내용은 제안되지 않습니다.';

  @override
  String get autofillUseFingerprint => '지문 사용';

  @override
  String get autofillUsePassword => '마스터 비밀번호 사용';

  @override
  String get autofillPickTitle => '로그인 선택';

  @override
  String get autofillSaveTitle => 'Keyvault에 저장할까요?';

  @override
  String get autofillSaveBody => '이 로그인을 이 기기에 보관합니다. 아무것도 보내지 않습니다.';

  @override
  String autofillSaveFor(String app) {
    return '$app용';
  }

  @override
  String get autofillSignerTitle => '이 앱의 서명이 바뀌었습니다';

  @override
  String get autofillSignerBody =>
      '채우기를 요청한 앱은 연결해 둔 앱이 아닙니다. Keyvault는 그 로그인을 제안하지 않습니다.';

  @override
  String get autofillDontFill => '채우지 않음';

  @override
  String get autofillSuggestion => '예시 은행';

  @override
  String get autofillUpdateTitle => '비밀번호를 업데이트할까요?';

  @override
  String get autofillUpdateBody =>
      '이 사용자 이름의 로그인이 이미 있습니다. 이 기기의 비밀번호만 바꿉니다. 아무것도 보내지 않습니다.';

  @override
  String get autofillUpdateAction => '비밀번호 업데이트';

  @override
  String get autofillTrustSignature => '새 서명 신뢰';

  @override
  String get autofillTrustBody => '새 서명을 저장하려면 마스터 비밀번호를 입력하세요. 지문으로는 부족합니다.';

  @override
  String get autofillTrustAction => '신뢰하고 계속';

  @override
  String get autofillNoMatch => '이 화면에 맞는 저장된 로그인이 없습니다.';

  @override
  String get autofillHistory => '기록';

  @override
  String get autoSync => '자동 동기화';

  @override
  String get autoSyncHelp =>
      '잠금을 풀 때, 앱으로 돌아올 때, 내용을 바꾼 뒤, 그리고 앱이 잠길 때 동기화합니다.';

  @override
  String get icloudSync => 'iCloud';

  @override
  String get icloudSyncHelp => '암호화된 사본을 iCloud에 둡니다.';

  @override
  String get folderSync => '폴더 동기화';

  @override
  String get folderSyncHelp => '고른 폴더에 암호화된 사본을 둡니다.';

  @override
  String get folderChooseTitle => '폴더 고르기';

  @override
  String get folderChooseBody =>
      '이 휴대폰, 카드, 또는 드라이브의 폴더를 고르세요. Keyvault는 그 안에 Keyvault 폴더를 만들고 암호화된 보관함과 백업만 저장합니다. 다른 앱이 그 폴더를 동기화할 수 있습니다.';

  @override
  String get folderChooseButton => '폴더 고르기';

  @override
  String get folderSampleName => '문서 / Keyvault';

  @override
  String get folderSubfolderHelp => '파일은 고른 폴더 안의 Keyvault 폴더에 있습니다.';

  @override
  String get folderVaultSample => 'vault.keyvault · 18 KB';

  @override
  String get restoreVaultMissing =>
      '그 폴더와 그 안의 Keyvault 폴더에서 암호화된 보관함을 찾지 못했습니다.';

  @override
  String get lastSynced => '마지막 동기화';

  @override
  String get lastSyncedSample => '오늘, 2:14';

  @override
  String get syncNow => '지금 동기화';

  @override
  String get backupsKept => '보관 중인 암호화 백업';

  @override
  String get followsAutoSync => '자동 동기화를 따름';

  @override
  String get stopSyncing => '동기화 중지';

  @override
  String get syncResultTitle => '동기화가 끝났습니다';

  @override
  String get syncAdded => '추가';

  @override
  String get syncUpdated => '업데이트';

  @override
  String get syncConflicts => '동기화 충돌';

  @override
  String get syncDifferentVaultTitle => '이 사본은 다른 보관함입니다';

  @override
  String get syncDifferentVaultBody =>
      '폴더의 파일은 이 보관함의 것이 아닙니다. 바꾸지 않았습니다. 이 휴대폰의 항목은 그대로입니다.';

  @override
  String get folderUnavailableTitle => '폴더를 사용할 수 없습니다';

  @override
  String get folderUnavailableBody =>
      'Keyvault가 그 폴더를 더 이상 읽을 수 없습니다. 이 휴대폰의 보관함은 그대로입니다. 다시 폴더를 고르면 이어집니다.';

  @override
  String get chooseAgain => '다시 고르기';

  @override
  String get restoreFolder => '폴더에서 복원';

  @override
  String get restoreFolderHelp =>
      '동기화한 폴더나 그 안의 Keyvault 폴더를 고르세요. Keyvault가 암호화된 보관함을 연 다음 마스터 비밀번호를 묻습니다.';

  @override
  String get syncStatusSynced => '동기화됨';

  @override
  String get categorySecureNote => '보안 메모';

  @override
  String get websiteOrApp => '웹사이트 또는 앱';

  @override
  String get moreFields => '더 많은 항목';

  @override
  String get fewerFields => '간단히 보기';

  @override
  String get discardItemTitle => '이 항목을 버릴까요?';

  @override
  String get discardItemBody => '입력한 내용은 저장되지 않습니다.';

  @override
  String get discard => '버리기';

  @override
  String get keepEditing => '계속 편집';

  @override
  String get sheetHandle => '시트 손잡이';

  @override
  String get importPreviewTitle => '가져오기 미리보기';

  @override
  String get importAdded => '추가';

  @override
  String get importUpdated => '업데이트';

  @override
  String get importSkipped => '건너뜀';

  @override
  String get importDeleteExport => '내보낸 파일 삭제';

  @override
  String get importDeleteExportBody => '이 파일은 평문입니다. 가져오기가 끝나면 삭제하세요.';

  @override
  String get historyPrevious => '이전 비밀번호';

  @override
  String get attachmentsTitle => '첨부 파일';

  @override
  String get expiryReminder => '2027년 1월 12일에 만료';

  @override
  String get expiryGeneric => '곧 만료되는 항목이 있습니다';

  @override
  String get travelMode => '여행 모드';

  @override
  String get travelSafe => '여행에 안전';

  @override
  String get attachCaps => '파일당 10 MB · 전체 100 MB';

  @override
  String get travelHonest =>
      '안전하다고 표시하지 않은 항목은 이 휴대폰에서 지워집니다. 이 휴대폰에 남은 사본은 암호화되어 있어도, 보관함을 억지로 연 사람을 막지 못합니다.';

  @override
  String get locked => '잠김';

  @override
  String searchItems(int count) {
    return '항목 $count개 검색';
  }

  @override
  String get filterAll => '전체';

  @override
  String get weakPassword => '취약한 비밀번호';

  @override
  String get reusedPassword => '재사용된 비밀번호';

  @override
  String reusedWith(String title) {
    return '$title와(과) 재사용됨';
  }

  @override
  String samePasswordAs(String title) {
    return '$title와(과) 같은 비밀번호';
  }

  @override
  String get changeAction => '변경';

  @override
  String get copyCode => '코드 복사';

  @override
  String get passwordsMatch => '비밀번호가 일치합니다';

  @override
  String get noRecovery =>
      '복구 수단은 없습니다. 마스터 비밀번호를 잊으면 누구도 이 보관함을 열 수 없습니다. 백업을 보관하세요.';

  @override
  String stepOf(int step, int total) {
    return '$total단계 중 $step단계';
  }

  @override
  String get biometricStepTitle => '지문으로 잠금 해제할까요?';

  @override
  String get biometricStepBody => '터치로 Keyvault를 엽니다. 마스터 비밀번호도 항상 사용할 수 있습니다.';

  @override
  String get biometricStayInAndroid =>
      '지문은 Android에 남습니다. Keyvault는 지문을 보지 않습니다.';

  @override
  String get biometricAfterRestart => '다시 시작한 뒤에는 마스터 비밀번호를 한 번 묻습니다.';

  @override
  String get biometricChangeLater => '설정 > 보안에서 언제든 바꿀 수 있습니다.';

  @override
  String get turnOnFingerprint => '지문 켜기';

  @override
  String get notNow => '나중에';

  @override
  String get appearance => '화면 모양';

  @override
  String get settingsAppearanceHelp => '어둡게 · Liquid Glass';

  @override
  String get lockNowShort => '지금 잠그기';

  @override
  String vaultEncryptedOnDevice(int count) {
    return '항목 $count개 · 이 기기에 암호화되어 저장됨';
  }

  @override
  String securityValue(String timeout) {
    return '자동 잠금 $timeout · 마스터 비밀번호';
  }

  @override
  String get autofillOffHelp => 'Android가 다른 앱에서 저장된 로그인을 제안하게 합니다.';

  @override
  String syncBackupValue(String status) {
    return '폴더 동기화 · $status';
  }

  @override
  String sharingContactsCount(int count) {
    return '연락처 $count명';
  }

  @override
  String get advancedHelp => '백업, 유출 확인, 모두 지우기';

  @override
  String get aboutHelp => '릴리스 노트, 라이선스, 개인정보';

  @override
  String get languageValueSystem => '시스템 언어';

  @override
  String get syncing => '동기화 중…';

  @override
  String get syncError => '동기화 오류';

  @override
  String get syncFailed => '동기화 실패';

  @override
  String get syncFailedBody => '폴더에 쓰지 못했습니다. 이 휴대폰의 보관함은 그대로이며 계속 사용할 수 있습니다.';

  @override
  String get retryNow => '지금 다시 시도';

  @override
  String retryingIn(int seconds) {
    return '$seconds초 후 다시 시도';
  }

  @override
  String get unavailable => '사용할 수 없음';

  @override
  String get synced => '동기화됨';

  @override
  String get chooseFolder => '폴더 선택';

  @override
  String get folderPermissionNote => 'Keyvault는 이 폴더만 읽고 씁니다. 새 권한은 없습니다.';

  @override
  String get stopSyncingHelp => '동기화를 중지하면 폴더 권한을 놓고 파일은 그대로 둡니다.';

  @override
  String get restoreAsNew => '새 보관함으로 복원';

  @override
  String get keepPhoneCopy => '휴대폰 사본 유지';

  @override
  String get rollbackTitle => '폴더 사본이 더 오래되었습니다';

  @override
  String get rollbackBody =>
      '이 파일은 이 휴대폰이 마지막으로 쓴 파일보다 오래되었습니다. 동기화 앱이 예전 사본을 되돌렸을 수 있습니다. 휴대폰 사본을 유지했습니다.';

  @override
  String conflictBanner(int count) {
    return '항목 $count개가 두 기기에서 바뀌었습니다. 더 새로운 편집을 남겼고, 다른 버전은 백업 1에 있습니다.';
  }

  @override
  String get review => '검토';

  @override
  String get lastResult => '마지막 결과';

  @override
  String lastResultSummary(int added, int updated) {
    return '$added개 추가 · $updated개 업데이트';
  }

  @override
  String get syncReadFolder => '폴더 사본 읽기';

  @override
  String get syncMergeItems => '항목 병합';

  @override
  String get syncWriteFile => '암호화된 파일 쓰기';

  @override
  String mergingItems(int count) {
    return '항목 $count개 병합 중';
  }

  @override
  String get restoreFolderStepsTitle => '다음 단계';

  @override
  String get restoreFolderStep1 => 'Keyvault가 폴더의 파일을 엽니다';

  @override
  String get restoreFolderStep2 => '마스터 비밀번호로 이 휴대폰에서 잠금을 해제합니다';

  @override
  String get restoreFolderStep3 => '이 휴대폰의 보관함이 바뀝니다';

  @override
  String get restoreReplaceWarning => '선택한 파일로 이 기기의 보관함을 바꿀까요? 되돌릴 수 없습니다.';

  @override
  String get backupUsesTodayPassword =>
      '백업은 오늘 쓰는 마스터 비밀번호로 열립니다. 파일을 안전한 곳에 두세요.';

  @override
  String get lastBackupNever => '마지막 백업 · 없음';

  @override
  String auditNeedAttention(int need, int total) {
    return '로그인 $total개 중 $need개가 확인이 필요합니다';
  }

  @override
  String get fixAction => '수정';

  @override
  String get fixNext => '다음 수정';

  @override
  String get checksHeading => '검사';

  @override
  String get oldPasswords => '오래된 비밀번호';

  @override
  String get twoFaSetUp => '2단계 인증 설정됨';

  @override
  String get excludedFromAuditRow => '점검에서 제외';

  @override
  String get emptyVaultTitle => '아직 항목이 없습니다';

  @override
  String get emptyVaultBody => '첫 로그인을 추가하세요. 모든 내용은 이 휴대폰에서 암호화됩니다.';

  @override
  String get addItemHelp => '사용자 이름, 비밀번호, 웹사이트';

  @override
  String get importBackupHelp => '암호화된 Keyvault 파일 열기';

  @override
  String get setupHeading => '설정';

  @override
  String get turnOnAutofill => '자동 완성 켜기';

  @override
  String get turnOnAutofillHelp => '다른 앱에서 로그인 채우기';

  @override
  String get fingerprintUnlock => '지문 잠금 해제';

  @override
  String get backUpToFolder => '폴더에 백업';

  @override
  String get backUpToFolderHelp => '암호화된 사본을 둡니다';

  @override
  String locksAgain(String timeout) {
    return '백그라운드에서 $timeout 후 다시 잠깁니다';
  }

  @override
  String get wrongPasswordHint =>
      '마스터 비밀번호가 올바르지 않습니다. 키보드 언어를 확인한 뒤 다시 시도하세요.';

  @override
  String get tooManyTries => '시도 횟수 초과';

  @override
  String get tooManyTriesBody => '안전을 위해 잠시 기다린 뒤 다시 시도하세요.';

  @override
  String get fingerprintAfterWait => '대기가 끝나면 지문을 다시 사용할 수 있습니다.';

  @override
  String get autofillStep1 => 'Android 설정 열기';

  @override
  String get autofillStep2 => '비밀번호 및 계정, 그다음 자동 완성 서비스';

  @override
  String get autofillStep3 => 'Keyvault 선택';

  @override
  String get autofillWhatYouSee => '표시되는 화면 · Android';

  @override
  String get autofillNone => '없음';

  @override
  String get autofillTrustFill => '잠금 해제 후에만 채웁니다';

  @override
  String get autofillTrustMatch => '저장한 앱이나 사이트에서만 사용합니다';

  @override
  String get autofillTrustLocal => '이 휴대폰 밖으로 나가지 않습니다';

  @override
  String get chooseAnotherFile => '다른 파일 선택';

  @override
  String get encryptedLabel => '암호화됨';

  @override
  String get previewHeading => '미리보기';

  @override
  String get themeHelpGlass => '서리 낀 표면입니다. 위의 밝게, 어둡게, 시스템 선택을 따릅니다.';

  @override
  String get newItem => '새 항목';

  @override
  String get syncFinished => '동기화 완료';

  @override
  String get folderCopyOlder => '폴더 사본이 더 오래되었습니다';

  @override
  String get openAudit => '점검 열기';

  @override
  String get lockAction => '잠금';

  @override
  String get allGood => '양호';

  @override
  String weakCount(int count) {
    return '취약 $count';
  }

  @override
  String reusedCount(int count) {
    return '재사용 $count';
  }

  @override
  String okCount(int count) {
    return '양호 $count';
  }

  @override
  String get autofillMatches => '자동 완성 일치';

  @override
  String get shareWithContact => '연락처와 공유';

  @override
  String get shareWithContactHelp => '상대의 공유 키로 잠급니다';

  @override
  String get website => '웹사이트';

  @override
  String get oneTimeSetup => '일회용 코드 설정 키';

  @override
  String get optional => '선택 사항';

  @override
  String get addANote => '메모 추가';

  @override
  String get generatorInline => '생성기 옵션';

  @override
  String get useInThisLogin => '이 로그인에 사용';

  @override
  String get passwordHistory => '기록';

  @override
  String passwordHistoryCount(int count) {
    return '이전 비밀번호 $count개';
  }

  @override
  String get passwordHistoryEmpty => '이전 비밀번호 없음';

  @override
  String get passwordHistoryHelp => '이 항목이 예전에 쓰던 비밀번호';

  @override
  String get clearHistory => '기록 지우기';

  @override
  String get clearHistoryTitle => '비밀번호 기록을 지울까요?';

  @override
  String get clearHistoryBody => '이 항목의 이전 비밀번호가 삭제됩니다. 현재 비밀번호는 그대로입니다.';

  @override
  String historyReplaced(String when) {
    return '$when에 바뀜';
  }

  @override
  String get importFromApp => '다른 앱에서 가져오기';

  @override
  String get importFromAppHelp =>
      'Chrome, Samsung Pass, Bitwarden, Enpass, 1Password 또는 KeePass';

  @override
  String get importSourceTitle => '비밀번호 가져오기';

  @override
  String get importSourceBody => '내보내기 파일을 만든 앱을 고르세요. 파일은 이 휴대폰에만 있습니다.';

  @override
  String get importChrome => 'Chrome / Google 비밀번호 관리자';

  @override
  String get importChromeHelp => 'CSV';

  @override
  String get importBitwarden => 'Bitwarden';

  @override
  String get importBitwardenHelp => '암호화되었거나 일반 JSON, CSV';

  @override
  String get importEnpass => 'Enpass';

  @override
  String get importEnpassHelp => '암호화된 백업(.enpassbackup, .enpassvault) 또는 JSON';

  @override
  String get importOnePassword => '1Password';

  @override
  String get importOnePasswordHelp => '.1pux 보관 파일 또는 CSV';

  @override
  String get importKeePass => 'KeePass / KeePassXC';

  @override
  String get importKeePassHelp => '암호화된 보관함(.kdbx)';

  @override
  String get importUnlockTitle => '백업 잠금 해제';

  @override
  String get importUnlockBody =>
      '이 내보내기의 마스터 비밀번호를 입력하세요. 복호화는 이 휴대폰에서만 이루어집니다.';

  @override
  String get importMasterPassword => '마스터 비밀번호';

  @override
  String get importAddKeyfile => '키 파일 추가(선택)';

  @override
  String get importClearKeyfile => '키 파일 지우기';

  @override
  String get importDecryptPreview => '잠금 해제 후 미리보기';

  @override
  String get importWrongPassword => '이 백업을 열 수 있는 비밀번호가 아닙니다.';

  @override
  String get importBitwardenAccountEncrypted =>
      '이 Bitwarden 파일은 계정에 묶여 있습니다. 비밀번호로 보호된 암호화 JSON으로 내보내세요.';

  @override
  String get importInvalidFile => '이 앱의 내보내기 파일로 읽을 수 없습니다.';

  @override
  String get importChooseFile => '내보내기 파일 선택';

  @override
  String get importDuplicates => '중복';

  @override
  String get importToAdd => '새 항목';

  @override
  String get importWarnings => '경고';

  @override
  String get importUpdateDuplicates => '같은 로그인의 비밀번호 바꾸기';

  @override
  String get importSkipDuplicates => '중복 건너뛰기';

  @override
  String get importDoneTitle => '가져오기 완료';

  @override
  String get importFileDeleted => '평문 내보내기 파일을 삭제했습니다.';

  @override
  String get importFileKeep => '내보내기 파일을 직접 삭제하세요. 이 휴대폰이 지우지 못했습니다.';

  @override
  String get importPlaintextWarning => '내보내기 파일은 평문입니다. 가져오기가 끝나면 삭제하세요.';

  @override
  String get encryptedBitwarden =>
      '이 Bitwarden 파일은 계정에 묶여 있습니다. 비밀번호로 보호된 암호화 JSON으로 내보내세요.';

  @override
  String get importRejected => '거부';

  @override
  String get coverLockedTitle => '보관함 잠김';

  @override
  String get coverPasswordsHidden => '커버에서는 비밀번호를 숨깁니다';

  @override
  String get coverTouchFor2fa => '2FA를 위해 센서를 터치하세요';

  @override
  String get coverQuickCopy => '2FA 빠른 복사';

  @override
  String get coverOneTimeCode => '일회용 코드';

  @override
  String get coverNoCodes => '저장된 일회용 코드가 없습니다';

  @override
  String get coverGlanceSetting => '커버 화면 2FA 보기';

  @override
  String get coverGlanceHelp =>
      '휴대폰을 접으면 커버에 일회용 코드만 남깁니다. 비밀번호는 숨깁니다. 끄면 보관함이 잠깁니다.';

  @override
  String get flexReadOnly => '읽기 전용 위쪽 · Flex 모드';

  @override
  String get revealAction => '보기';

  @override
  String get coverCopy => '복사';

  @override
  String get privacyHeading => '개인정보 보호';

  @override
  String get syncOff => '꺼짐';

  @override
  String get expiryReminders => '만료 알림';

  @override
  String get expiryRemindersHelp =>
      '카드, 신분증, 메모의 날짜가 가까워지면 일반 알림을 보냅니다. 알림에는 항목 이름이 나오지 않습니다.';

  @override
  String get expiryLeadTime => '미리 알림';

  @override
  String expiryLeadDays(int days) {
    return '$days일';
  }

  @override
  String expiresOn(String date) {
    return '$date에 만료';
  }

  @override
  String expiresInDays(int days) {
    return '$days일 후 만료';
  }

  @override
  String get expiresToday => '오늘 만료';

  @override
  String get expiredBadge => '만료됨';

  @override
  String get expiringSoon => '곧 만료';

  @override
  String get expiryDate => '만료일';

  @override
  String get expiryDateHint => 'YYYY-MM-DD';

  @override
  String get clearExpiry => '날짜 지우기';

  @override
  String get travelModeOn => '여행 모드가 켜져 있습니다. 여행에 안전하다고 표시한 항목만 보입니다.';

  @override
  String get travelModeHelp => '여행에 안전하지 않은 항목을 숨깁니다. 항목은 보관함에 암호화된 채로 남습니다.';

  @override
  String get travelModeConfirm => '여행 모드를 끄려면 확인하세요';

  @override
  String get attachFile => '파일 첨부';

  @override
  String attachmentUsage(String used, String limit) {
    return '$used / $limit MB';
  }

  @override
  String get attachmentDelete => '첨부 삭제';

  @override
  String get attachmentViewer => '첨부 파일';

  @override
  String get attachmentTooLarge => '파일이 10 MB 제한을 넘습니다.';

  @override
  String get attachmentVaultFull => '이 보관함의 첨부 용량이 100 MB에 도달했습니다.';

  @override
  String get notifyExpiryTitle => 'Keyvault';

  @override
  String get notifyExpiryBody => 'Keyvault에 곧 만료되는 항목이 있습니다';

  @override
  String get websiteIcons => '웹사이트 아이콘';

  @override
  String get websiteIconsHelp => '기본값은 꺼짐입니다. 켜면 도메인 이름만 요청합니다.';

  @override
  String get clearIconCache => '아이콘 캐시 지우기';

  @override
  String get iconCacheCleared => '아이콘 캐시를 지웠습니다';

  @override
  String get passwordCopied => '비밀번호를 복사했습니다';

  @override
  String get usernameCopied => '사용자 이름을 복사했습니다';

  @override
  String get otpCopied => '일회용 코드를 복사했습니다';

  @override
  String get favorites => '즐겨찾기';

  @override
  String get auditReused => '재사용';

  @override
  String get encryptionAndRecovery => '암호화 및 복구';

  @override
  String get vaultFormatLabel => '보관함 형식';

  @override
  String get vaultFormatV2 => 'v2';

  @override
  String get vaultFormatLegacy => '이전 형식';

  @override
  String get kdfPresetLabel => 'Argon2id KDF';

  @override
  String kdfPresetSummary(String preset, int memory, int passes, int lanes) {
    return '$preset · $memory KiB · $passes회 · $lanes레인';
  }

  @override
  String get kdfStandard => '표준';

  @override
  String get kdfStrong => '강력';

  @override
  String get kdfHigh => '최고';

  @override
  String get kdfCustom => '사용자 지정';

  @override
  String get benchmarkAndUpgradeKdf => 'KDF 측정 및 업그레이드';

  @override
  String get kdfUpgradeHelp =>
      '이 기기에서 잠금 해제 시간을 측정한 뒤, 고른 설정으로 비밀번호 슬롯만 다시 감쌉니다.';

  @override
  String get benchmarkKdf => '측정';

  @override
  String get upgradeKdf => 'KDF 업그레이드';

  @override
  String kdfBenchmarkResult(int millis) {
    return '잠금 해제 유도에 $millis ms가 걸렸습니다.';
  }

  @override
  String get emergencyRecoveryKey => '긴급 복구 키';

  @override
  String get recoveryKeyReady => '복구 키가 감싸진 슬롯으로 저장되어 있습니다.';

  @override
  String get recoveryKeyMissing => '마스터 비밀번호를 잃었을 때 열 수 있도록 복구 키를 만드세요.';

  @override
  String get generateRecoveryKey => '복구 키 만들기';

  @override
  String get rotateRecoveryKey => '복구 키 교체';

  @override
  String get recoveryKeyHelp =>
      '이 키를 적어 두고 오프라인에 보관하세요. Keyvault는 복구 키 원문을 저장하지 않습니다.';

  @override
  String get copyRecoveryKey => '복구 키 복사';

  @override
  String get savedRecoveryKey => '복구 키를 저장했습니다';

  @override
  String get useRecoveryKey => '복구 키 사용';

  @override
  String get recoveryUnlockHelp => '이 보관함의 긴급 복구 키를 입력하세요.';

  @override
  String get recoveryKeyField => '복구 키';

  @override
  String get unlockWithRecoveryKey => '복구 키로 잠금 해제';

  @override
  String get useMasterPassword => '마스터 비밀번호 사용';

  @override
  String get wrongRecoveryKey => '복구 키가 올바르지 않습니다.';

  @override
  String get recoverySetNewPasswordHelp =>
      '보관함이 열렸습니다. 지금 새 마스터 비밀번호를 정할 수 있습니다.';

  @override
  String get setNewMasterPassword => '새 마스터 비밀번호 설정';

  @override
  String get skipNewPassword => '현재 마스터 비밀번호 유지';

  @override
  String get chooseIcon => '아이콘 선택';

  @override
  String get changeIcon => '아이콘 변경';

  @override
  String get removeIcon => '제거';

  @override
  String get customIconInvalid =>
      'Keyvault가 사용할 수 있는 PNG, JPEG, WebP 이미지가 아닙니다.';

  @override
  String get currentMasterPassword => '현재 마스터 비밀번호';

  @override
  String get passwordRequired => '마스터 비밀번호를 입력하세요.';

  @override
  String get masterPasswordUpdated => '마스터 비밀번호를 바꿨습니다';

  @override
  String get vaultErased => '보관함을 지웠습니다';

  @override
  String get kdfUpgraded => 'KDF를 업그레이드했습니다';

  @override
  String get recoveryKeyUpdated => '복구 키를 준비했습니다';

  @override
  String get hardwareKeys => '하드웨어 키';

  @override
  String get hardwareKeysHelp => '마스터 비밀번호와 NFC 또는 USB-C FIDO2 키로 잠금을 해제합니다.';

  @override
  String get addHardwareKey => '하드웨어 키 추가';

  @override
  String get hardwareKeyNickname => '키 이름';

  @override
  String get hardwareTransportNfc => 'NFC';

  @override
  String get hardwareTransportUsb => 'USB-C';

  @override
  String hardwareKeyAddedOn(String date) {
    return '$date에 추가됨';
  }

  @override
  String get removeHardwareKey => '제거';

  @override
  String get requireHardwareKey => '하드웨어 키 필요';

  @override
  String get hardwareTapPrompt => 'NFC 키를 대거나 USB-C 하드웨어 키를 연결하세요.';

  @override
  String get hardwareWaiting => '하드웨어 키를 기다리는 중…';

  @override
  String get hardwarePin => '하드웨어 키 PIN';

  @override
  String get hardwareNfcDisabled => '하드웨어 키를 쓰려면 NFC를 켜세요.';

  @override
  String get hardwareUsbDenied => 'USB 권한이 거부되었습니다.';

  @override
  String get hardwareUnsupported => '이 키는 hmac-secret을 지원하지 않습니다.';

  @override
  String get hardwareCancelled => '하드웨어 키 요청이 취소되었습니다.';

  @override
  String get hardwarePinRequired => '하드웨어 키 PIN을 입력하세요.';

  @override
  String get hardwarePinInvalid => '하드웨어 키 PIN이 올바르지 않습니다.';

  @override
  String get hardwareKeyAdded => '하드웨어 키를 추가했습니다';

  @override
  String get hardwareKeyRemoved => '하드웨어 키를 제거했습니다';

  @override
  String get useRecoveryKeyFallback => '복구 키 사용';

  @override
  String get gotIt => '확인';

  @override
  String settingHelpTooltip(String title) {
    return '$title 설명';
  }

  @override
  String get helpVaultFormatTitle => '보관함 형식';

  @override
  String get helpVaultFormatBody =>
      '보관함 형식 v2는 인증된 헤더와 비밀번호 슬롯, 선택적인 복구·하드웨어 키 슬롯을 저장합니다. 이전 보관함도 열 수 있고 변조를 더 쉽게 알아챌 수 있습니다.';

  @override
  String get helpKdfTitle => 'Argon2id KDF';

  @override
  String get helpKdfBody =>
      'Argon2id는 마스터 비밀번호를 보관함 키로 바꿉니다. 더 강한 설정은 메모리와 시간을 더 써서, 이 기기에서 비밀번호를 추측하기 어렵게 합니다.';

  @override
  String get helpHardwareKeysTitle => '하드웨어 키';

  @override
  String get helpHardwareKeysBody =>
      'FIDO2 키는 NFC 또는 USB-C로 마스터 비밀번호와 함께 잠금을 해제합니다. 실제 키 없이는 Keyvault가 다시 쓸 수 있는 비밀이 키 밖으로 나오지 않습니다.';

  @override
  String get helpRecoveryKeyTitle => '긴급 복구 키';

  @override
  String get helpRecoveryKeyBody =>
      '마스터 비밀번호를 잊었을 때 복구 키로 보관함을 열 수 있습니다. 적어 두고 오프라인에 보관하세요. Keyvault는 복구 키 원문을 저장하지 않습니다.';

  @override
  String get helpClipboardTitle => '클립보드 지우기';

  @override
  String get helpClipboardBody =>
      '비밀번호를 복사하면 Keyvault가 잠시 뒤 클립보드에서 지울 수 있습니다. 다른 앱이 나중에 읽어 갈 가능성을 줄입니다.';

  @override
  String get helpScreenshotsTitle => '스크린샷 허용';

  @override
  String get helpScreenshotsBody =>
      '기본적으로 스크린샷이 막혀 있어 보관함 내용이 최근 앱이나 화면 녹화에 남지 않습니다. 화면을 남겨야 할 때만 켜세요.';

  @override
  String get helpSharingKeysTitle => '공유 키';

  @override
  String get helpSharingKeysBody =>
      '공유 키는 신뢰하는 상대에게 보낼 항목을 암호화합니다. 어떤 앱으로 보내도, 짝이 맞는 키를 가진 연락처만 열 수 있습니다.';

  @override
  String get helpFolderSyncTitle => '동기화 및 백업';

  @override
  String get helpFolderSyncBody =>
      '폴더 동기화는 고른 폴더에 암호화된 보관함 사본을 둡니다. 클라우드 드라이브 폴더여도 폴더에는 암호문만 보입니다.';

  @override
  String get helpBreachCheckTitle => '유출 확인';

  @override
  String get helpBreachCheckBody =>
      '유출 확인은 k-익명성을 씁니다. 짧은 해시 앞부분만 보내고 비밀번호 전체는 보내지 않습니다. 비밀번호를 드러내지 않고도 알려진 유출에 있었는지 볼 수 있습니다.';

  @override
  String get helpAutofillTitle => '자동 입력';

  @override
  String get helpAutofillBody =>
      '자동 입력은 다른 앱과 브라우저에서 저장한 로그인을 제안합니다. 이 기기에만 머물고, 보관함을 연 뒤에만 채웁니다.';

  @override
  String get settingsAutofillPasskeys => '자동 입력 및 패스키';

  @override
  String get categoryPasskey => '패스키';

  @override
  String get passkeyEmpty => '아직 패스키가 없습니다';

  @override
  String get passkeyEmptyHelp =>
      'Android 패스키 설정에서 Keyvault를 켠 뒤, 사이트나 앱이 여기에 패스키를 저장할 수 있습니다.';

  @override
  String get passkeyRpId => '사이트';

  @override
  String get passkeyUsername => '사용자 이름';

  @override
  String passkeyCreated(String date) {
    return '만든 날짜 $date';
  }

  @override
  String passkeyLastUsed(String date) {
    return '마지막 사용 $date';
  }

  @override
  String get passkeyNeverUsed => '아직 사용하지 않음';

  @override
  String get passkeyDelete => '패스키 삭제';

  @override
  String get passkeyDeleteTitle => '이 패스키를 삭제할까요?';

  @override
  String get passkeyDeleteBody =>
      '사이트는 더 이상 Keyvault의 이 패스키를 받지 않습니다. 다른 기기에 삭제를 알리기 위해 표시는 남겨 둡니다.';

  @override
  String get passkeyLinked => '연결된 패스키';

  @override
  String get passkeyStandalone => '이 보관함에 저장됨';

  @override
  String get passkeyAlgorithmEs256 => 'ES256';

  @override
  String get passkeyAlgorithmEd25519 => 'Ed25519';

  @override
  String get passkeysCredentialManager => '패스키(Android Credential Manager)';

  @override
  String get passkeysCredentialManagerHelp =>
      'Android가 앱과 브라우저에서 Keyvault 패스키를 제안하게 합니다.';

  @override
  String get passkeysOpenSettings => '패스키 설정 열기';

  @override
  String get passkeysOpenSettingsFailed =>
      'Android가 패스키 설정을 열지 못했습니다. 설정에서 비밀번호, 패스키 및 자동 입력을 여세요.';

  @override
  String get passkeysStatusUnsupported => 'Android 14 필요';

  @override
  String get passkeysStatusOff => '꺼짐';

  @override
  String get passkeysStatusOn => '켜짐';

  @override
  String get helpPasskeysTitle => '패스키';

  @override
  String get helpPasskeysBody =>
      '패스키는 비밀번호를 입력하지 않고 로그인하게 합니다. Keyvault는 패스키를 이 보관함에 두고 로그인에 연결할 수 있습니다. Keyvault 서버로는 아무것도 보내지 않습니다.';

  @override
  String get passkeysAppleTitle => '패스키(Apple 자동 완성)';

  @override
  String get passkeysAppleHelp =>
      '패스키는 이 보관함에 남고 로그인에 연결할 수 있습니다. 서명된 Apple 빌드에서 네이티브 Apple 자동 완성을 쓸 수 있습니다.';

  @override
  String get passkeysDesktopTitle => '패스키';

  @override
  String get passkeysDesktopHelp =>
      '이 기기에서 앱 안 패스키 보관함과 로그인 연결이 지금 동작합니다. 데스크톱과 브라우저 WebAuthn 자동 입력은 v26에서 제공할 예정입니다.';

  @override
  String get passkeysStatusApple => '앱 안 보관함 사용 중';

  @override
  String get passkeysStatusDesktop => '앱 안 보관함 사용 중';

  @override
  String get autofillHostOther =>
      '이 플랫폼의 시스템 자동 입력 없이도 패스키를 저장하고 연결할 수 있습니다. 보관함은 이 기기에 남습니다.';

  @override
  String get passkeyProviderUnlockTitle => '패스키를 쓰려면 잠금 해제';

  @override
  String get passkeyProviderUnlockBody => '본인인지 확인하세요. 성공할 때까지 패스키는 보관함에 남습니다.';

  @override
  String get passkeyProviderCreateTitle => '이 패스키를 저장할까요?';

  @override
  String passkeyProviderCreateBody(String rp, String user) {
    return 'Keyvault가 $rp용 패스키를 $user(으)로 보관합니다.';
  }

  @override
  String get passkeyProviderGetTitle => '이 패스키를 사용할까요?';

  @override
  String passkeyProviderGetBody(String rp, String user) {
    return '$rp에 $user(으)로 로그인합니다.';
  }

  @override
  String get passkeyProviderConfirm => '계속';

  @override
  String get passkeyProviderCancel => '취소';

  @override
  String get passkeyLinkLogin => '로그인에 연결';

  @override
  String get passkeyChangeLogin => '로그인 바꾸기';

  @override
  String get passkeyUnlinkLogin => '연결 해제';

  @override
  String get passkeyLinkedLogin => '연결된 로그인';

  @override
  String get passkeyNoLinkedLogin => '로그인에 연결되지 않음';

  @override
  String get passkeyPickLogin => '로그인 선택';

  @override
  String get passkeyLinkPasskey => '패스키 연결';

  @override
  String get passkeyNoUnlinked => '연결되지 않은 패스키가 없습니다';

  @override
  String get cloudSyncHelpTitle => '영지식 동기화';

  @override
  String get cloudSyncHelpBody =>
      'Keyvault는 무엇이든 올리기 전에 이 기기에서 보관함을 암호화합니다. 원격 저장소에는 봉인된 파일과 시각·해시만 있는 짧은 메모만 보입니다. 제목, 사용자 이름, 비밀번호, 패스키, 아이콘은 보이지 않습니다.';

  @override
  String get cloudSyncHelpWebdavTitle => 'WebDAV';

  @override
  String get cloudSyncHelpWebdavBody =>
      'WebDAV는 직접 고른 서버에 파일을 두는 표준 방식입니다. Keyvault는 암호화된 보관함만 올립니다. https를 쓰세요. 네트워크가 전송 중인 봉인 파일을 볼 수 있음을 받아들일 때만 http를 쓰세요.';

  @override
  String get cloudSyncHelpS3Title => 'S3 호환 저장소';

  @override
  String get cloudSyncHelpS3Body =>
      'Cloudflare R2, Backblaze B2, MinIO, AWS S3, Wasabi와 함께 동작합니다. 엔드포인트, 버킷, 키를 입력합니다. Keyvault가 이 기기에서 요청에 서명하고 암호화된 보관함만 올립니다.';

  @override
  String get cloudSyncHelpOauthTitle => '계정 로그인';

  @override
  String get cloudSyncHelpOauthBody =>
      'Google Drive와 Dropbox는 로그인을 요청합니다. Keyvault는 로그인 비밀을 이 기기에 두는 PKCE를 씁니다. 토큰은 보관함 키로 암호화되어 저장되며 일반 설정에는 남지 않습니다.';

  @override
  String get cloudSyncHelpIcloudTitle => 'iCloud Drive';

  @override
  String get cloudSyncHelpIcloudBody =>
      'iCloud Drive 동기화는 iPhone, iPad, Mac에서 동작합니다. 다른 시스템에서는 그 상태를 보여 주고 버튼은 동작하지 않습니다. 이 기기에서는 아무것도 올라가지 않습니다.';

  @override
  String get cloudSyncHelpFolderTitle => '로컬 폴더';

  @override
  String get cloudSyncHelpFolderBody =>
      '이 기기의 폴더, 카드, 또는 다른 앱이 이미 동기화하는 폴더입니다. Keyvault는 같은 암호화된 보관함을 쓰고 클라우드 대상과 같은 병합 규칙을 사용합니다.';

  @override
  String get cloudProviderGdrive => 'Google Drive';

  @override
  String get cloudProviderOnedrive => 'OneDrive';

  @override
  String get cloudProviderDropbox => 'Dropbox';

  @override
  String get cloudProviderIcloud => 'iCloud Drive';

  @override
  String get cloudProviderWebdav => 'WebDAV';

  @override
  String get cloudProviderS3 => 'S3 호환';

  @override
  String get cloudProviderFolder => '로컬 폴더';

  @override
  String get cloudStatusConnected => '연결됨';

  @override
  String get cloudStatusSynced => '동기화됨';

  @override
  String get cloudStatusOffline => '오프라인';

  @override
  String get cloudStatusConflict => '충돌';

  @override
  String get cloudStatusNotConfigured => '설정되지 않음';

  @override
  String get cloudStatusFailed => '동기화 실패';

  @override
  String get cloudFolderPermission => '폴더 접근 권한이 해제되었습니다. 폴더를 다시 고르세요.';

  @override
  String get cloudAppleOnly => 'iOS 및 macOS 전용';

  @override
  String get cloudChooseProvider => '동기화 대상 선택';

  @override
  String get cloudSetup => '설정';

  @override
  String get cloudDisconnect => '연결 해제';

  @override
  String get cloudTestConnection => '연결 시험';

  @override
  String get cloudServerUrl => '서버 URL';

  @override
  String get cloudUsername => '사용자 이름';

  @override
  String get cloudPassword => '비밀번호';

  @override
  String get cloudRemoteFolder => '원격 폴더';

  @override
  String get cloudHttpWarning =>
      '이 주소는 http를 사용합니다. 봉인된 보관함이 네트워크에 보일 수 있습니다. 그 네트워크를 믿을 때만 계속하세요.';

  @override
  String get cloudAllowHttp => '이 서버에 http 허용';

  @override
  String get cloudEndpoint => '엔드포인트 URL';

  @override
  String get cloudRegion => '지역';

  @override
  String get cloudBucket => '버킷';

  @override
  String get cloudPrefix => '경로 접두사';

  @override
  String get cloudAccessKey => '액세스 키';

  @override
  String get cloudSecretKey => '비밀 키';

  @override
  String get cloudClientId => '클라이언트 ID';

  @override
  String get cloudRedirectUri => '리디렉션 URI';

  @override
  String get cloudAuthCode => '인증 코드';

  @override
  String get cloudOpenSignIn => '로그인 링크 만들기';

  @override
  String get cloudFinishSignIn => '로그인 마치기';

  @override
  String get cloudSignInLink => '로그인 링크';

  @override
  String get cloudAutoSyncUnlockSave => '잠금 해제와 저장 때 자동 동기화';

  @override
  String get cloudNeverSynced => '아직 동기화하지 않음';

  @override
  String cloudConflictBanner(int count) {
    return '아무것도 잃지 않도록 충돌 사본 $count개를 보관했습니다.';
  }

  @override
  String get cloudConnectionOk => '연결에 성공했습니다';

  @override
  String get cloudConnectionFailed => '연결에 실패했습니다';

  @override
  String get cloudBearerToken => 'Bearer 토큰';

  @override
  String get cloudIcloudUnavailable =>
      'iCloud Drive는 iPhone, iPad, Mac에서 사용할 수 있습니다.';

  @override
  String get cloudFileSyncTitle => '클라우드 파일 동기화 (Google Drive 또는 기기)';

  @override
  String get cloudFileSyncSubtitle =>
      'Drive 또는 이 기기에서 파일을 고릅니다. 계정 설정이 필요 없습니다.';

  @override
  String get cloudFileSyncHelpTitle => '클라우드 파일 동기화';

  @override
  String get cloudFileSyncHelpBody =>
      '시스템 선택기로 암호화된 보관함 파일 하나를 만들거나 엽니다. Google Drive와 기기 폴더가 모두 동작합니다. Keyvault는 그 계정의 다른 파일을 보지 않습니다.';

  @override
  String get cloudFileCreate => '동기화 보관함 파일 만들기';

  @override
  String get cloudFileOpen => '기존 보관함 파일 열기';

  @override
  String get cloudSignInGoogle => 'Google로 로그인';

  @override
  String get cloudSignInMicrosoft => 'Microsoft로 로그인';

  @override
  String get cloudSignInDropbox => 'Dropbox로 로그인';

  @override
  String get cloudSignOut => '연결 해제 / 로그아웃';

  @override
  String get cloudSignInUnavailable => '이 빌드에서는 계정 로그인이 아직 켜져 있지 않습니다.';

  @override
  String get cloudSignInUseFileSync =>
      '위의 클라우드 파일 동기화로 Google Drive와 바로 동기화하세요.';

  @override
  String get cloudAdvancedSelfHosted => '고급 (직접 호스팅)';

  @override
  String get desktopSettingsTitle => '데스크톱';

  @override
  String get desktopSettingsSubtitle => '창, 유휴 잠금, 클립보드, 트레이';

  @override
  String get desktopSettingsHelpTitle => '데스크톱';

  @override
  String get desktopSettingsHelpBody =>
      '이 옵션은 Windows, macOS, Linux 앱에 적용됩니다. 자동 잠금은 보안의 유휴 타이머를 그대로 씁니다. 클립보드 자동 지우기도 보안의 타이머를 씁니다. 트레이로 닫기는 시스템 트레이가 있을 때 창을 숨깁니다. 헤드리스 Linux에서는 창이 그냥 닫힙니다.';

  @override
  String get desktopAutoLockHelp =>
      '보안의 자동 잠금 타이머를 사용합니다. 그 시간 동안 입력이 없으면 보관함이 잠깁니다.';

  @override
  String get desktopClipboardHelp =>
      '보안의 클립보드 지우기 타이머를 사용합니다. 복사한 비밀번호는 그 시간이 지나면 지워집니다.';

  @override
  String get desktopCloseToTray => '트레이로 닫기';

  @override
  String get desktopCloseToTrayHelp =>
      '창을 닫아도 트레이에서 Keyvault를 유지합니다. 트레이가 없으면 창을 닫을 때 종료됩니다.';

  @override
  String get browserExtensionTitle => '브라우저 확장';

  @override
  String get browserExtensionSubtitle => '잠금 해제된 데스크톱 보관함에서 로그인을 채웁니다';

  @override
  String get browserExtensionHelpTitle => '브라우저 확장';

  @override
  String get browserExtensionHelpBody =>
      '확장은 마스터 비밀번호나 보관함을 저장하지 않습니다. 잠금 해제된 Keyvault 데스크톱 앱에 맞는 로그인을 요청합니다. 보관함이 잠겨 있으면 확장 프로그램은 잠김을 보여 주고 비밀을 받지 않습니다. 브라우저 통합 설치는 Chrome, Chromium, Edge, Brave, Firefox용 네이티브 메시징 파일을 씁니다. 그다음 브라우저에 Keyvault 확장을 추가하세요.';

  @override
  String get browserExtensionConnected => '연결됨';

  @override
  String get browserExtensionLocked => '잠김';

  @override
  String get browserExtensionInstalled => '이 사용자에 브라우저 통합이 설치되어 있습니다.';

  @override
  String get browserExtensionNotInstalled => '아직 브라우저 통합이 설치되지 않았습니다.';

  @override
  String get browserExtensionPairing => '브라우저 페어링 허용';

  @override
  String get browserExtensionPairingHelp =>
      '이 옵션이 꺼져 있으면 확장은 잠긴 것으로 처리되고 비밀을 받지 않습니다.';

  @override
  String get browserExtensionInstall => '브라우저 통합 설치';

  @override
  String get browserExtensionInstallDone => '이 사용자에 네이티브 메시징 매니페스트를 썼습니다.';

  @override
  String get browserExtensionInstallMissingHost =>
      '앱 옆에서 keyvault-nmh 도우미를 찾지 못했습니다.';

  @override
  String get vaultSwitcher => '보관함';

  @override
  String get vaultSettingsSubtitle => '개인용, 업무용처럼 보관함을 따로 나눠 쓸 수 있어요.';

  @override
  String get vaultScreenHelp => '보관함마다 따로 잠기고, 비밀번호도 각각 달라요.';

  @override
  String get vaultRename => '보관함 이름 바꾸기';

  @override
  String get helpVaultsTitle => '보관함';

  @override
  String get helpVaultsBody =>
      '보관함은 개인용, 업무용처럼 따로 잠가 두는 모음입니다. 보관함마다 비밀번호가 다릅니다. 보관함에서 바꾸거나 새로 만들 수 있습니다.';

  @override
  String get vaultPersonal => '개인';

  @override
  String get vaultNew => '새 보관함';

  @override
  String get vaultAdd => '보관함 추가';

  @override
  String get vaultManage => '보관함 관리';

  @override
  String get vaultName => '보관함 이름';

  @override
  String get vaultCreate => '보관함 만들기';

  @override
  String get vaultDelete => '보관함 삭제';

  @override
  String vaultDeleteConfirm(String name) {
    return '$name을(를) 삭제할까요? 되돌릴 수 없습니다.';
  }

  @override
  String vaultItemCount(int count) {
    return '항목 $count개';
  }

  @override
  String get vaultIdLabel => '보관함 ID';

  @override
  String get categorySsh => 'SSH 키';

  @override
  String get categoryApi => 'API 토큰';

  @override
  String get sshComment => '설명';

  @override
  String get sshPublicKey => '공개 키';

  @override
  String get sshPrivateKey => '개인 키';

  @override
  String get sshFingerprint => '지문';

  @override
  String get sshGenerate => 'Ed25519 키 만들기';

  @override
  String get sshCopyPublic => '공개 키 복사';

  @override
  String get sshCopyFingerprint => '지문 복사';

  @override
  String get sshCopyPrivate => '개인 키 복사';

  @override
  String get apiProvider => '서비스';

  @override
  String get apiToken => '토큰';

  @override
  String get apiScopes => '범위';

  @override
  String get apiEnvironment => '환경';

  @override
  String get customFields => '사용자 지정 필드';

  @override
  String get customFieldAdd => '사용자 지정 필드 추가';

  @override
  String get customFieldLabel => '이름';

  @override
  String get customFieldValue => '값';

  @override
  String get customFieldText => '텍스트';

  @override
  String get customFieldHidden => '숨김';

  @override
  String get customFieldUrl => 'URL';

  @override
  String get customFieldDate => '날짜';

  @override
  String get customFieldTotp => '일회용 코드';

  @override
  String get moveUp => '위로';

  @override
  String get reveal => '표시';

  @override
  String get copy => '복사';

  @override
  String get filterWeak => '약함';

  @override
  String get filterReused => '재사용';

  @override
  String get filterExpiring => '만료 예정';

  @override
  String get filterHas2fa => '2FA 있음';

  @override
  String get filterAttachments => '첨부 파일';

  @override
  String get bulkSelect => '선택';

  @override
  String bulkSelected(int count) {
    return '$count개 선택됨';
  }

  @override
  String get bulkAddTag => '태그 추가';

  @override
  String get bulkMoveShort => '이동';

  @override
  String get bulkTagShort => '태그';

  @override
  String bulkDeleteConfirm(int count) {
    return '항목 $count개를 삭제할까요?';
  }

  @override
  String get moveToVault => '보관함으로 이동';

  @override
  String get copyToVault => '보관함으로 복사';

  @override
  String get emergencyKitTitle => '비상 키트';

  @override
  String get emergencyKitSubtitle => '인쇄용 오프라인 복구 용지';

  @override
  String get emergencyKitUnlock => '비상 키트를 미리 보려면 마스터 비밀번호를 입력하세요.';

  @override
  String get emergencyKitPasswordBlank => '마스터 비밀번호: 직접 적으세요. 인쇄되지 않습니다.';

  @override
  String get emergencyKitInstructions =>
      '이 용지는 오프라인에 보관하세요. 보관함 파일을 복원한 뒤 적어 둔 마스터 비밀번호를 입력합니다. 잊었다면 복구 키를 사용하세요.';

  @override
  String get emergencyKitSave => 'PDF 저장';

  @override
  String get helpEmergencyKitTitle => '비상 키트';

  @override
  String get helpEmergencyKitBody =>
      '비상 키트는 보관함 이름, 보관함 ID, 만든 날짜가 있는 인쇄용 용지입니다. 마스터 비밀번호는 인쇄되지 않습니다. 비밀번호는 직접 적고, 보관함 파일과 떨어진 오프라인 장소에 보관하세요. 생성은 이 기기에서만 이루어지며 네트워크를 쓰지 않습니다.';

  @override
  String get recentlyDeleted => '최근 삭제된 항목';

  @override
  String get recentlyDeletedEmpty => '최근 삭제된 항목이 없습니다.';

  @override
  String get recentlyDeletedHelpTitle => '최근 삭제된 항목';

  @override
  String get recentlyDeletedHelpBody =>
      '삭제한 항목은 30일 동안 여기에 남습니다. 복원하면 다시 사용할 수 있습니다. 영구 삭제 또는 휴지통 비우기는 항목을 완전히 지웁니다. 30일이 지나면 자동으로 삭제됩니다.';

  @override
  String daysRemaining(int count) {
    return '$count일 남음';
  }

  @override
  String get restoreItem => '복원';

  @override
  String get deletePermanently => '영구 삭제';

  @override
  String get emptyTrash => '휴지통 비우기';

  @override
  String get emptyTrashConfirm => '최근 삭제된 항목을 모두 영구 삭제할까요?';

  @override
  String get deletePermanentlyConfirm => '이 항목을 영구 삭제할까요? 되돌릴 수 없습니다.';

  @override
  String get scanQrCode => 'QR 코드 스캔';

  @override
  String get scanTotpHelp =>
      '2단계 인증 설정 QR 코드를 스캔합니다. TOTP 비밀 키가 채워지고, 제목이나 사용자 이름이 비어 있으면 함께 채워집니다.';

  @override
  String get totpQrInvalid => '유효한 2단계 인증 설정 코드가 아닙니다.';

  @override
  String get totpScanUnavailable => '이 기기에서는 카메라로 QR 코드를 스캔할 수 없습니다.';

  @override
  String get totpScanPermissionDenied =>
      '2단계 인증 설정 코드를 스캔하려면 카메라 권한이 필요합니다. 카메라 접근을 허용한 뒤 다시 시도하세요.';

  @override
  String get totpScanHint => '프레임 안에 2FA QR 코드를 맞춰 주세요';

  @override
  String get toggleFlashlight => '손전등 켜기/끄기';

  @override
  String get categoryWifi => 'Wi-Fi';

  @override
  String get wifiSsid => '네트워크 이름';

  @override
  String get wifiSecurity => '보안 유형';

  @override
  String get wifiSecurityWpa2 => 'WPA2/WPA3';

  @override
  String get wifiSecurityWpa => 'WPA';

  @override
  String get wifiSecurityWep => 'WEP';

  @override
  String get wifiSecurityOpen => '개방형';

  @override
  String get wifiHidden => '숨겨진 네트워크';

  @override
  String get wifiHiddenYes => '예';

  @override
  String get wifiHiddenNo => '아니요';

  @override
  String get wifiHiddenHelp => '네트워크가 이름을 알리지 않으면 켜세요.';

  @override
  String get shareViaQr => 'QR로 공유';

  @override
  String wifiQrCaption(String ssid) {
    return '이 코드를 스캔하면 $ssid에 연결됩니다.';
  }

  @override
  String get wifiQrHelpTitle => 'Wi-Fi 공유';

  @override
  String get wifiQrHelpBody =>
      'QR 코드에 네트워크 이름, 비밀번호, 보안 유형이 들어 있습니다. 코드를 스캔한 사람은 네트워크에 연결할 수 있습니다.';

  @override
  String get auditDuplicates => '중복 항목';

  @override
  String get duplicatesTitle => '중복 항목 찾기';

  @override
  String get duplicatesEmpty => '중복된 로그인 항목이 없습니다.';

  @override
  String get duplicatesHelpTitle => '중복 항목';

  @override
  String get duplicatesHelpBody =>
      '같은 웹사이트와 사용자 이름을 가진 로그인 항목이 여기에 모입니다. 병합하면 더 완전한 항목을 남기고 나머지 항목은 최근 삭제된 항목으로 옮깁니다.';

  @override
  String get mergeDuplicates => '병합';

  @override
  String get moveToTrash => '휴지통으로 이동';

  @override
  String duplicateGroupSubtitle(String host, String username) {
    return '$host · $username';
  }

  @override
  String get syncConflictsHelpTitle => '동기화 충돌';

  @override
  String get syncConflictsHelpBody =>
      '같은 항목이 두 기기에서 바뀌면 두 버전을 모두 보관합니다. 비교한 뒤 이 기기, 동기화된 버전, 또는 둘 다를 남길 수 있습니다.';

  @override
  String get conflictReviewTitle => '충돌 검토';

  @override
  String get conflictReviewEmpty => '동기화 충돌이 없습니다.';

  @override
  String get keepThisDevice => '이 기기 유지';

  @override
  String get keepSyncedVersion => '동기화된 버전 유지';

  @override
  String get keepBoth => '둘 다 유지';

  @override
  String get syncedVersion => '동기화된 버전';

  @override
  String get conflictField => '필드';

  @override
  String get autofillInline => '키보드 위 인라인 제안';

  @override
  String get autofillInlineHelp => 'Android 11 이상에서 키보드 위에 Keyvault 칩을 보여 줍니다.';

  @override
  String get autofillInlineHelpBody =>
      'Android 11 이상에서는 키보드 위에 칩을 제안할 수 있습니다. 키보드가 칩을 지원하지 않으면 일반 드롭다운으로 돌아갑니다. 비밀 값은 잠금을 해제한 뒤에만 채워집니다.';

  @override
  String get autofillCards => '신용 카드 채우기';

  @override
  String get autofillCardsHelp => '결제 양식에서 저장한 카드를 제안합니다.';

  @override
  String get autofillCardsHelpBody =>
      '카드 번호, 유효기간, 보안 코드를 묻는 양식에서 잠금 해제한 보관함의 카드를 제안합니다. 먼저 잠금을 해제해야 하며, 첫 제안에는 카드 번호가 들어가지 않습니다.';

  @override
  String get autofillIdentity => '신원 정보 채우기';

  @override
  String get autofillIdentityHelp => '저장한 이름, 주소, 전화, 이메일을 제안합니다.';

  @override
  String get autofillIdentityHelpBody =>
      '이름, 주소, 전화, 이메일을 묻는 양식에서 잠금 해제한 보관함의 신원 항목을 제안합니다. 먼저 잠금을 해제해야 합니다.';

  @override
  String get autofillSavePrompt => '새 로그인 저장 묻기';

  @override
  String get autofillSavePromptHelp => '로그인 후 항목을 저장하거나 업데이트할지 묻습니다.';

  @override
  String get autofillSavePromptHelpBody =>
      'Android가 새 비밀번호, 카드, 신원 정보를 보면 Keyvault가 저장을 물을 수 있습니다. 보관함이 잠겨 있으면 먼저 잠금을 해제합니다. 같은 사용자 이름의 로그인은 새로 만들지 않고 업데이트합니다.';

  @override
  String get fillTotpAutomaticallyHelpBody =>
      '이 설정이 켜져 있고 양식에 일회용 코드 칸이 있으면, 잠금 해제 후 현재 코드를 채웁니다. 첫 제안에는 코드가 들어가지 않습니다.';

  @override
  String get importSamsung => 'Samsung Pass';

  @override
  String get importSamsungHelp => 'CSV, 탭 구분과 한국어 머리글 포함';

  @override
  String get importAutoDetect => '감지된 형식';

  @override
  String get importOverrideFormat => '다른 형식 선택';

  @override
  String get importLogins => '로그인';

  @override
  String get importCards => '카드';

  @override
  String get importIdentities => '신원';

  @override
  String get importNotes => '노트';

  @override
  String get importKeepBoth => '둘 다 유지';

  @override
  String get importReplaceDuplicates => '일치하는 항목 바꾸기';

  @override
  String get importPickFile => '내보내기 파일 선택';

  @override
  String get importPickFileHelp =>
      'Keyvault가 Chrome, Samsung Pass, Bitwarden, 1Password를 감지합니다. 형식은 직접 바꿀 수 있습니다.';

  @override
  String get backupKitTitle => '백업 및 비상 키트';

  @override
  String get backupKitSubtitle => '암호화 보관 파일, 복원, 인쇄용 복구 용지';

  @override
  String get kvbackupExport => '암호화된 .kvbackup 내보내기';

  @override
  String get kvbackupExportHelp =>
      '백업 비밀번호로 보관함과 첨부 파일을 감쌉니다. 파일은 평문으로 저장되지 않습니다.';

  @override
  String get kvbackupPassword => '백업 비밀번호';

  @override
  String get kvbackupConfirm => '백업 비밀번호 확인';

  @override
  String get kvbackupRestore => '.kvbackup에서 복원';

  @override
  String get kvbackupRestoreHelp =>
      '.kvbackup 파일을 고른 뒤 백업 비밀번호와 보관함 마스터 비밀번호를 입력하세요.';

  @override
  String get kvbackupWarning =>
      '.kvbackup 파일은 암호화됩니다. 백업 비밀번호는 오프라인에 보관하세요. Keyvault는 평문 보관 파일을 쓰지 않습니다.';

  @override
  String get kvbackupHelpTitle => '암호화된 백업';

  @override
  String get kvbackupHelpBody =>
      '내보내기는 Argon2id와 XChaCha20-Poly1305로 비밀번호가 걸린 .kvbackup 보관 파일을 만듭니다. 복원은 먼저 백업 비밀번호를 묻고, 그다음 안의 보관함 마스터 비밀번호를 묻습니다. 비밀번호가 틀리면 현재 보관함은 바뀌지 않습니다.';

  @override
  String get emergencyKitShare => 'PDF 공유';

  @override
  String get emergencyKitSync => '동기화';

  @override
  String get helpBackupKitTitle => '백업 및 비상 키트';

  @override
  String get helpBackupKitBody =>
      '이 화면에서 비밀번호가 걸린 .kvbackup 보관 파일을 내보내거나 복원하고, 비상 키트를 인쇄합니다. 키트에는 보관함 이름, 동기화 위치, 복구 순서가 들어갑니다. 마스터 비밀번호와 복구 키는 인쇄되지 않습니다.';

  @override
  String get swipeActionsTitle => '밀기 동작';

  @override
  String get swipeRightAction => '오른쪽으로 밀기';

  @override
  String get swipeLeftAction => '왼쪽으로 밀기';

  @override
  String get swipeActionOff => '끄기';

  @override
  String get helpSwipeActionsTitle => '밀기 동작';

  @override
  String get helpSwipeActionsBody =>
      '보관함 항목을 오른쪽이나 왼쪽으로 밀 때 할 일을 고릅니다. 표시를 지나 손을 떼면 동작이 실행됩니다. 끄기는 그 방향을 사용하지 않습니다. 항목에 비밀번호, 사용자 이름, 일회용 코드가 없으면 해당 복사 동작은 그 줄에서 쓸 수 없습니다.';
}
