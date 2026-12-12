/// Profile, shared network/auth error texts and a few Home strings.
const Map<String, String> profileEn = {
  // Profile
  'prof_title': 'My Profile',
  'prof_guest_user': 'Guest User',
  'prof_guest_account': 'Guest Account',
  'prof_account_settings': 'Account Settings',
  'prof_personal_info': 'Personal Information',
  'prof_personal_info_desc': 'Edit your personal details',
  'prof_settings_desc': 'Language, interests and notifications',
  'prof_edit_title': 'Edit Profile',
  'prof_guest_edit_title': 'Create an Account',
  'prof_guest_edit_msg':
      'You need to create an account to edit your profile and upload a profile picture.',
  'prof_sign_in_create': 'Sign In / Create Account',
  'prof_go_back': 'Go Back',
  'prof_change_photo': 'Change Photo',
  'prof_remove_photo': 'Remove Photo',
  'prof_update_details': 'Update your personal details below.',
  'prof_first_name_hint': 'Enter your first name',
  'prof_last_name_hint': 'Enter your last name',
  'prof_first_name_required': 'First name is required',
  'prof_last_name_required': 'Last name is required',
  'prof_save_changes': 'Save Changes',
  'prof_no_changes_title': 'No Changes',
  'prof_no_changes_msg': 'You have not changed any information.',
  'prof_error': 'Error',
  'prof_success': 'Success',
  'prof_load_failed': 'Failed to load profile.',
  'prof_updated': 'Profile updated successfully.',
  'prof_update_failed': 'Failed to update profile.',
  'prof_photo_updated': 'Profile picture updated.',
  'prof_upload_error': 'Upload Error',
  'prof_no_photo_title': 'No photo',
  'prof_no_photo_msg': 'There is no profile picture to remove.',
  'prof_photo_removed': 'Profile picture removed successfully.',
  'prof_photo_remove_failed': 'Failed to remove profile picture.',
  'prof_logout_failed': 'Failed to log out. Please try again.',
  'prof_err_image_size': 'Image size must not exceed 5 MB.',
  'prof_err_image_format': 'Unsupported image format.',
  'prof_err_upload': 'Failed to upload image. Please try again.',

  // Network
  'net_no_internet_title': 'No Internet Connection',
  'net_no_internet_msg':
      'Please check your internet connection and try again.',

  // Auth errors thrown by AuthService
  'auth_err_profile_create':
      'Could not create your user profile. Please try again.',
  'auth_err_email_in_use': 'This email is already registered.',
  'auth_err_weak_password': 'Password is too weak.',
  'auth_err_op_not_allowed': 'Email and password registration is disabled.',
  'auth_err_too_many': 'Too many attempts. Please try again later.',
  'auth_err_network': 'Please check your internet connection.',
  'auth_err_invalid_credentials': 'Invalid email or password.',
  'auth_err_not_verified': 'Please verify your email before logging in.',
  'auth_err_user_not_found': 'No account found with this email.',

  // Home
  'home_plan_trip': 'Plan a trip',
};

const Map<String, String> profileAr = {
  // Profile
  'prof_title': 'ملفي الشخصي',
  'prof_guest_user': 'مستخدم زائر',
  'prof_guest_account': 'حساب زائر',
  'prof_account_settings': 'إعدادات الحساب',
  'prof_personal_info': 'المعلومات الشخصية',
  'prof_personal_info_desc': 'عدّل بياناتك الشخصية',
  'prof_settings_desc': 'اللغة والاهتمامات والإشعارات',
  'prof_edit_title': 'تعديل الملف الشخصي',
  'prof_guest_edit_title': 'أنشئ حسابا',
  'prof_guest_edit_msg':
      'تحتاج إلى إنشاء حساب لتعديل ملفك الشخصي ورفع صورة.',
  'prof_sign_in_create': 'تسجيل الدخول / إنشاء حساب',
  'prof_go_back': 'رجوع',
  'prof_change_photo': 'تغيير الصورة',
  'prof_remove_photo': 'حذف الصورة',
  'prof_update_details': 'حدّث بياناتك الشخصية بالأسفل.',
  'prof_first_name_hint': 'أدخل اسمك الأول',
  'prof_last_name_hint': 'أدخل اسم العائلة',
  'prof_first_name_required': 'الاسم الأول مطلوب',
  'prof_last_name_required': 'اسم العائلة مطلوب',
  'prof_save_changes': 'حفظ التغييرات',
  'prof_no_changes_title': 'لا توجد تغييرات',
  'prof_no_changes_msg': 'لم تغيّر أي معلومات.',
  'prof_error': 'خطأ',
  'prof_success': 'تم بنجاح',
  'prof_load_failed': 'تعذر تحميل الملف الشخصي.',
  'prof_updated': 'تم تحديث الملف الشخصي بنجاح.',
  'prof_update_failed': 'تعذر تحديث الملف الشخصي.',
  'prof_photo_updated': 'تم تحديث صورة الملف الشخصي.',
  'prof_upload_error': 'خطأ في الرفع',
  'prof_no_photo_title': 'لا توجد صورة',
  'prof_no_photo_msg': 'لا توجد صورة شخصية لحذفها.',
  'prof_photo_removed': 'تم حذف الصورة الشخصية بنجاح.',
  'prof_photo_remove_failed': 'تعذر حذف الصورة الشخصية.',
  'prof_logout_failed': 'تعذر تسجيل الخروج. حاول مرة أخرى.',
  'prof_err_image_size': 'يجب ألا يتجاوز حجم الصورة 5 ميجابايت.',
  'prof_err_image_format': 'صيغة الصورة غير مدعومة.',
  'prof_err_upload': 'تعذر رفع الصورة. حاول مرة أخرى.',

  // Network
  'net_no_internet_title': 'لا يوجد اتصال بالإنترنت',
  'net_no_internet_msg': 'تحقق من اتصالك بالإنترنت وحاول مرة أخرى.',

  // Auth errors thrown by AuthService
  'auth_err_profile_create': 'تعذر إنشاء ملفك الشخصي. حاول مرة أخرى.',
  'auth_err_email_in_use': 'هذا البريد الإلكتروني مسجل بالفعل.',
  'auth_err_weak_password': 'كلمة المرور ضعيفة.',
  'auth_err_op_not_allowed':
      'التسجيل بالبريد الإلكتروني وكلمة المرور غير مفعّل.',
  'auth_err_too_many': 'محاولات كثيرة. حاول مرة أخرى لاحقاً.',
  'auth_err_network': 'تحقق من اتصالك بالإنترنت.',
  'auth_err_invalid_credentials': 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
  'auth_err_not_verified': 'يرجى تأكيد بريدك الإلكتروني قبل تسجيل الدخول.',
  'auth_err_user_not_found': 'لا يوجد حساب بهذا البريد الإلكتروني.',

  // Home
  'home_plan_trip': 'خطط لرحلة',
};
