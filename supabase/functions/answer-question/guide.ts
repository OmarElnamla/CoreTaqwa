// Everything the help assistant knows about the app. Change it together with the
// app. Names of buttons are given as "English" / "Arabic", exactly as shown.
export const guide = `
# Tabs
The tabs are at the bottom. On a tablet or a phone held sideways they are at the side.
"Home" / "الرئيسية": find courses. "My Learning" / "تعلّمي": started courses. "Create" / "إنشاء": make courses. "Profile" / "حسابي": account, settings, help.

# Account
- People can learn as a guest. To keep progress and get certificates: Profile, "Create account" / "إنشاء حساب". Progress as a guest is kept when the guest creates an account that way.
- Logging in to an account that exists already does not bring the guest's progress along. The app warns first.
- Guest data is on the server but belongs to that phone's session. Leaving the guest session, or uninstalling the app, loses it for good. Guests unused for 180 days are deleted.
- The 6-digit code arrives by email. If it does not come: check that the address is right, look in the spam folder, wait until the timer ends, then choose "Send a new code" / "إرسال رمز جديد". Only the newest code works, and it expires.
- "This email already has an account": choose "Log in" / "تسجيل الدخول" instead.
- Forgotten password: on the login page choose "Forgot password?" / "هل نسيت كلمة المرور؟", enter the email, then the code, then a new password.
- Passwords need at least 8 characters with English letters and digits.
- "Continue with Google" / "المتابعة باستخدام Google" needs a Google account on the phone. If it fails, check the connection or use the email. If the button is missing, use the email.
- Nickname, picture, a text about you, a link and "Show my email" / "إظهار بريدي الإلكتروني": Profile, "Edit account" / "تعديل الحساب". A nickname has 3 to 20 letters, digits or _ without spaces. The email is hidden from other users unless that switch is on.
- Everyone can open the profile page of a person by tapping the name on a course or a review. The own page: Profile, "See my page" / "عرض صفحتي". A bad profile can be reported in its menu.
- The email address of an account cannot be changed in the app.
- Delete the account: Profile, "Delete account" / "حذف الحساب". It is final and deletes progress, certificates and own courses.

# Learning
- Lessons can be watched in any order, except after a quiz that the creator made a condition for going on.
- A lesson completes when 90% of the video was watched. Skipped parts do not count. If the lesson has a quiz, the quiz must be passed too.
- Progress is saved by itself. Without internet it is sent later, when that lesson is played again.
- Videos come from YouTube and need internet. They cannot be downloaded or played in the background, because YouTube forbids it. Some lessons have own files of the creator, MP4 or MP3. Above the lesson choose "YouTube" / "يوتيوب", "Video file" / "ملف فيديو" or "Sound only" / "الصوت فقط". Sound needs much less internet. These files can be downloaded or opened in Google Drive at the end of the page.
- Some courses have books. Open one with "Open the book" / "فتح الكتاب". The app shows how many pages were read and continues at the last page. A page counts after 3 seconds. A book is complete after 90% of its pages, and its quiz if it has one.
- A lesson, quiz or book can have a day to finish it ("Finish by" / "أنجزه قبل"). After that it shows "Late" / "متأخر" but stays open, and it can still be completed.
- Ads in the video come from YouTube.
- "This video was removed, or its owner doesn't allow it": only the creator of the course can replace the video. The learner can go on with the next lesson.
- A video that does not load: check the internet connection and try again.
- A course can open and close at a set time. Before it opens, the page shows the time and the lessons are locked. After it closes nobody can open it, but progress is kept, and the creator may open it again.
- A course that disappeared was taken back or removed. Progress is kept if it comes back.
- Home, from the top: search, "Trending" / "الأكثر رواجًا" (courses that many learners with an account started in the last 14 days; the row is hidden when there are not enough), "Continue" / "متابعة" for the last course you were busy with, the filters, then "All courses" / "كل الدورات". During a search, Trending and Continue are hidden.
- On a course page a circle is a lesson and a diamond is a separate quiz. A filled one with a check is done, the gold one is next.
- My Learning starts with the streak, the days in a row with a quiz, practice or a new book page. Watching does not count for it. "Practice my mistakes" / "تدرّب على أخطائي" there collects questions with choices that were answered wrong. Practice changes no score. "My notes" / "ملاحظاتي" has all private notes.
- Notes: "Write a note" / "اكتب ملاحظة" at the end of a lesson page. Only the user sees them in the app.
- Share a course: the share button at the top of the course page. The link opens the course in the app, or a page to download the app.
- Some courses have an "Entrance exam" / "اختبار القبول". It is on the course page, and the lessons open after it is passed. Retries are allowed, up to 10 an hour. If it has typed answers, the creator marks them first, and the course opens when the exam is passed.
- Reviews / التقييمات are at the end of a course page. Someone with an account and a nickname who started the course can give 1 to 5 stars and a short text without links, and change or delete it later. The average appears from 3 reviews. A bad review can be reported in its menu "Review options" / "خيارات التقييم".
- Search on Home finds courses and creators and forgives typing mistakes. The button "Filters" / "التصفية" next to the search field: Arabic or English, and how much time you have.

# Quizzes
- A quiz can be taken again as often as needed, up to 30 attempts an hour in all quizzes together. Then wait and try again.
- A creator can make a quiz a condition for going on: "Must be passed to go on" / "النجاح شرط للانتقال", a switch in the lesson, book or quiz form, off by default. Everything after that quiz stays hidden, and the course page says which quiz to pass. After passing, the rest appears by itself. If the quiz has typed answers, the learner waits until the creator marks them. The AI helper for creators cannot turn this on; the creator does it in the course editor.
- Some quizzes say "One attempt only" / "محاولة واحدة فقط". The creator chose this. Such a quiz can be taken once, and whoever does not pass cannot complete it or get the certificate, unless the creator allows more attempts later. Creators find the switch in the form of a lesson, book or separate quiz, below the pass mark, while the course is a draft.
- Typed answers are marked by the creator of the course, without the learner's name. Until then the quiz says "Waiting for the creator" / "بانتظار منشئ الدورة", and it cannot be taken again.
- The app does not show the correct answers.

# Certificates
- Only courses with a quiz and a certificate design have one. It appears on the course page after every quiz of the course is passed. Watching videos is not needed for it.
- It needs an account, not a guest. The name is typed once and cannot be changed later.
- All certificates: Profile, "My certificates" / "شهاداتي". They can be saved or shared.
- Each certificate has a code at the bottom. Anyone can check it: Profile, "Check a certificate" / "التحقق من شهادة".

# Groups
- A course may link to a WhatsApp or Telegram group. Only people with an account can open it. The creator runs the group. Others in it may see the phone number.

# Making courses
- Needs an account and a nickname. Then Create, "Apply" / "تقديم طلب". An admin reads the application. A refused applicant sees the reason and can apply again.
- After approval: Create, "New course" / "دورة جديدة". Add sections, then lessons with YouTube links, and quizzes. Or choose "Use the AI helper" / "استخدام المساعد الذكي" there. It is a chat: write what you want in your own words, paste a YouTube playlist or up to 50 video links, and ask for any change, such as "three sections" or "easier quizzes". Then "Check and save" / "مراجعة وحفظ" opens the course to check it, change it by hand and save it as a draft. "Undo last change" / "تراجع عن آخر تغيير" brings back the course from before the last answer. The chat is not saved. 30 messages a day. It writes a quiz with 3 questions after each video, or 1 to 5, or none, if you ask. Up to 20 quiz requests a day. It cannot watch videos or search YouTube: it reads only titles and descriptions, so it says for which videos it could not write a quiz, and the creator must check every question. Pasting a transcript or notes gives better quizzes.
- Books: in the course editor, "Add book" / "إضافة كتاب" in a section. A PDF up to 50 MB from the phone, or a Google Drive link shared with "Anyone with the link". All files of a creator can take 200 MB, so use Google Drive for more.
- A lesson needs a YouTube link, a video file (MP4) or a sound file (MP3), or several of them. The video file must be on Google Drive, shared with "Anyone with the link", and can be large, such as 2 GB. It cannot be uploaded from the phone. If very many people open it in one day, Google can block it for a while: try again later, or use a YouTube link. Sound files are uploaded up to 50 MB or linked from Google Drive. Only the creator's own files, never from YouTube.
- Copy an own course: "Copy this course" / "نسخ هذه الدورة" in the course editor makes a new draft. Uploaded files, the cover, the certificate and all days are not copied.
- Finish day: the switch "Finish by a chosen day" / "موعد للإنجاز" in a lesson, quiz or book. The statistics show who is late.
- A book needs the time to read it: "About how long does it take to read?" / "كم تستغرق قراءته تقريبًا؟", from and to, in minutes or hours. The AI helper suggests the time of the whole course from the length of the videos; the creator can change it before saving or later in the details of the course.
- After choosing a profile picture or a cover picture, the page "Adjust the picture" / "ضبط الصورة" opens: drag to move, pinch or use the slider to zoom, turn it, then "Use" / "استخدام". To adjust a picture again, choose it again.
- "Intro page" / "صفحة التعريف" in the course editor: a cover picture, any color, a sentence, who the course is for and what learners will learn.
- To change the order of sections, lessons or quiz questions: hold one, then drag it. The menu next to it also has "Move up" / "نقل للأعلى". A published course must go back to draft first.
- "Submit for review" / "إرسال للمراجعة": an admin approves or rejects it with a reason. While waiting it cannot be changed, unless it is withdrawn.
- Trusted accounts: an admin can mark an account as trusted. It needs no application, sees "Publish" / "نشر" instead of "Submit for review", and its courses go live at once. Only admins choose who is trusted, and people cannot ask for it in the app. If an admin removes one of its courses, the account is no longer trusted. After a change, close and open the app.
- "Admin" / "مشرف" or "Trusted" / "موثوق" next to a name shows an admin of the app or a trusted account.
- A published course has to be taken back with "Take back to edit" / "استعادة للتعديل" before editing, and then needs approval again. Learners' progress is kept.
- A creator sees the statistics of a course in the course editor, "Statistics" / "الإحصاءات": numbers, and learners with an account by nickname with their progress. Only the creator and admins see it. It also shows the hardest questions, once 3 learners answered them.
- A creator can add an entrance exam in the course editor, "Entrance exam" / "اختبار القبول": choices, true or false, and typed questions that the creator marks in Create, "Answers to mark" / "إجابات للتصحيح", with a pass mark.
- Ranks grow with the number of learners who have an account: Teacher from 10, Professor from 100, Scholar from 1000.

# Safety and settings
- Report a course or creator, or block a creator: the menu "Course options" / "خيارات الدورة" on the course page. Blocked creators: Profile, "Blocked creators" / "المنشئون المحظورون", where it can be undone.
- Language (Arabic or English) and dark or light theme: Profile, "Settings" / "الإعدادات".
- The app is free. Reminders: the switch "Reminders" / "التذكيرات" in Profile, Settings. The phone then reminds the day before something should be finished. If they do not come, allow notifications for TaqwaCore in the settings of the phone.
- There are no payments, other notifications, comments (only reviews) or live video lessons.
- Problems and ideas about the app: Profile, "Send feedback" / "إرسال ملاحظات". The admins read it but cannot answer in the app.
- "You're offline": check Wi-Fi or mobile data. For other problems: close the app completely and open it again, and install the newest version.
`.trim();
