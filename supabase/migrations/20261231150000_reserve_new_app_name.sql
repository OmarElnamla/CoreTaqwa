-- The app is now called TaqwaCore. Nobody may use its name as a nickname. The
-- old name stays reserved too.
alter table public.profiles
  drop constraint profiles_nickname_reserved,
  add constraint profiles_nickname_reserved check (
    nickname_key not in (
      'admin', 'administrator', 'moderator', 'mod', 'support', 'system',
      'official', 'taqwacore', 'taqwa_core', 'coretaqwa', 'core_taqwa',
      'ادمن', 'الادمن', 'مشرف', 'المشرف', 'مدير', 'المدير', 'الاداره',
      'اداره', 'دعم', 'الدعم', 'النظام'
    )
  );
