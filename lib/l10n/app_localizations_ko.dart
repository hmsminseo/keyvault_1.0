// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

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
  String get hidePassword => '비밀번호 숨기기';

  @override
  String get copyUsername => '사용자 이름 복사';

  @override
  String get copyPassword => '비밀번호 복사';

  @override
  String get copied => '복사했습니다. 30초 후에 클립보드가 지워집니다.';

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
  String get importConfirm => '이 기기의 보관함을 선택한 파일로 바꿀까요? 되돌릴 수 없습니다.';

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
}
