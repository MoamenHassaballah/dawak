import 'dart:io';

class ApiEndpoints {
  //static final baseUrl = "http://10.0.2.2:3001/";
  //"https://dawak-backend.vercel.app/"; //"http://localhost:3001/";

  static String get baseUrl {
    if (Platform.isAndroid) {
      return 'http://10.0.2.2:3001/';
      //"https://dawak-backend.vercel.app/"; //'http://10.0.2.2:3001/';
    } else if (Platform.isIOS || Platform.isMacOS || Platform.isLinux) {
      return 'http://localhost:3001/';
      "https://dawak-backend.vercel.app/"; // //'http://localhost:3001/';
    }

    throw UnsupportedError('Unsupported platform');
  }

  static final patientSignup = "/auth/patient/signup";
  static final pharmacySignup = "/auth/pharmacy/signup";
  static final login = "/auth/login";
  static final forgetPassword = "/auth/forget-password";
  static final verifyOtp = "/auth/verify-otp";
  static final verifySignupOtp = "/auth/verify-signup-otp";
  static final resendSignupOtp = "/auth/resend-signup-otp";
  static final resetPassword = "/auth/reset-password";
  static final patientProfile = "/patient/profile";
  static final patientProfileEmail = "/patient/profile/email";
  static final patientVerifyEmail = "/patient/profile/verify-email";
  static final patientProfilePassword = "/patient/profile/password";
  static final createRequests = "/requests/create";
  static final createRequestResponse = "/requests/response";
  static final pharmacyProfile = "/pharmacy/profile";
  static final pharmacyProfileEmail = "/pharmacy/profile/email";
  static final pharmacyVerifyEmail = "/pharmacy/profile/verify-email";
  static final pharmacyProfilePassword = "/pharmacy/profile/password";
  static final pharmacies = "/data-lists/pharmacies";
  static final patientRequests = "/data-lists/requests";
  static final patientRequestDetails = "/data-lists/request";
  static final pharmacyRequests = "/data-lists/pharmacy-requests";
}
