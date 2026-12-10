class ApiEndpoints {
  static final baseUrl =
      "https://dawak-backend.vercel.app/"; //"http://localhost:3001/";
  static final patientSignup = "/auth/patient/signup";
  static final pharmacySignup = "/auth/pharmacy/signup";
  static final login = "/auth/login";
  static final patientProfile = "/patient/profile";
  static final patientProfileEmail = "/patient/profile/email";
  static final patientProfilePassword = "/patient/profile/password";
  static final createRequests = "/requests/create";
  static final createRequestResponse = "/requests/response";
  static final pharmacyProfile = "/pharmacy/profile";
  static final pharmacyProfileEmail = "/pharmacy/profile/email";
  static final pharmacyProfilePassword = "/pharmacy/profile/password";
  static final pharmacies = "/data-lists/pharmacies";
  static final patientRequests = "/data-lists/requests";
  static final pharmacyRequests = "/data-lists/pharmacy-requests";
}
