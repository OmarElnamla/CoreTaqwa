-- Sample courses for LOCAL development only. `db push` does not send this file
-- to the hosted project. The sample creator has no password and cannot log in.
-- Safe to run more than once.

insert into auth.users (id, email, is_anonymous)
values ('5a000000-0000-0000-0000-000000000001', 'sample-creator@example.invalid', false)
on conflict (id) do nothing;

update public.profiles set nickname = 'sample_creator'
where id = '5a000000-0000-0000-0000-000000000001' and nickname is null;

insert into public.courses
  (id, creator_id, title, description, language, status, published_at) values
  ('c0000000-0000-0000-0000-000000000001', '5a000000-0000-0000-0000-000000000001',
   'Flutter layout basics',
   'Short official videos about the widgets that build a screen.',
   'en', 'published', now() - interval '3 days'),
  ('c0000000-0000-0000-0000-000000000002', '5a000000-0000-0000-0000-000000000001',
   'قصص متحركة قصيرة',
   'أفلام رسوم متحركة مفتوحة من مؤسسة Blender، مناسبة لتجربة الدروس الطويلة.',
   'ar', 'published', now() - interval '2 days'),
  ('c0000000-0000-0000-0000-000000000003', '5a000000-0000-0000-0000-000000000001',
   'The first YouTube video',
   'One 19-second lesson. Useful to check that a lesson can be completed.',
   'en', 'published', now() - interval '1 day'),
  ('c0000000-0000-0000-0000-000000000004', '5a000000-0000-0000-0000-000000000001',
   'Unfinished draft', 'Learners must never see this course.', 'en', 'draft', null)
on conflict (id) do nothing;

insert into public.sections (id, course_id, title, position) values
  ('5ec00000-0000-0000-0000-000000000001', 'c0000000-0000-0000-0000-000000000001', 'Placing widgets', 0),
  ('5ec00000-0000-0000-0000-000000000002', 'c0000000-0000-0000-0000-000000000001', 'Adding motion', 1),
  ('5ec00000-0000-0000-0000-000000000003', 'c0000000-0000-0000-0000-000000000002', 'مغامرات اللاما', 0),
  ('5ec00000-0000-0000-0000-000000000004', 'c0000000-0000-0000-0000-000000000002', 'أفلام أطول', 1),
  ('5ec00000-0000-0000-0000-000000000005', 'c0000000-0000-0000-0000-000000000003', 'Start here', 0),
  ('5ec00000-0000-0000-0000-000000000006', 'c0000000-0000-0000-0000-000000000004', 'Draft section', 0)
on conflict (id) do nothing;

insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('1e000000-0000-0000-0000-000000000001', '5ec00000-0000-0000-0000-000000000001', 'SafeArea', 'lkF0TQJO0bA', 0),
  ('1e000000-0000-0000-0000-000000000002', '5ec00000-0000-0000-0000-000000000001', 'Expanded', '_rnZaagadyo', 1),
  ('1e000000-0000-0000-0000-000000000003', '5ec00000-0000-0000-0000-000000000001', 'Wrap', 'z5iw2SeFx2M', 2),
  ('1e000000-0000-0000-0000-000000000004', '5ec00000-0000-0000-0000-000000000002', 'AnimatedContainer', 'yI-8QHpGIP4', 0),
  ('1e000000-0000-0000-0000-000000000005', '5ec00000-0000-0000-0000-000000000003', 'اللاما والسياج', 'Z4C82eyhwgU', 0),
  ('1e000000-0000-0000-0000-000000000006', '5ec00000-0000-0000-0000-000000000003', 'اللاما والبطريق', 'SkVqJ1SGeL0', 1),
  ('1e000000-0000-0000-0000-000000000007', '5ec00000-0000-0000-0000-000000000004', 'الأرنب الكبير', 'aqz-KE-bpKQ', 0),
  ('1e000000-0000-0000-0000-000000000008', '5ec00000-0000-0000-0000-000000000004', 'الربيع', 'WhWc3b3KhnY', 1),
  ('1e000000-0000-0000-0000-000000000009', '5ec00000-0000-0000-0000-000000000005', 'Me at the zoo', 'jNQXAC9IVRw', 0),
  ('1e000000-0000-0000-0000-000000000010', '5ec00000-0000-0000-0000-000000000006', 'Draft lesson', 'jNQXAC9IVRw', 0)
on conflict (id) do nothing;

-- Quizzes. "The first YouTube video" is the quickest way to test one.
update public.lessons set pass_percent = 50
where id = '1e000000-0000-0000-0000-000000000001';

insert into public.questions (id, lesson_id, type, prompt, position) values
  ('9e000000-0000-0000-0000-000000000001', '1e000000-0000-0000-0000-000000000009', 'multiple_choice', 'Which animals are behind the speaker?', 0),
  ('9e000000-0000-0000-0000-000000000002', '1e000000-0000-0000-0000-000000000009', 'multiple_choice', 'What does he find cool about them?', 1),
  ('9e000000-0000-0000-0000-000000000003', '1e000000-0000-0000-0000-000000000009', 'true_false', 'The video was recorded at a zoo.', 2),
  ('9e000000-0000-0000-0000-000000000004', '1e000000-0000-0000-0000-000000000001', 'multiple_choice', 'What does SafeArea protect your content from?', 0),
  ('9e000000-0000-0000-0000-000000000005', '1e000000-0000-0000-0000-000000000001', 'true_false', 'SafeArea adds padding around its child.', 1),
  ('9e000000-0000-0000-0000-000000000006', '1e000000-0000-0000-0000-000000000005', 'multiple_choice', 'ما الحيوان الرئيسي في هذا الفيلم؟', 0),
  ('9e000000-0000-0000-0000-000000000007', '1e000000-0000-0000-0000-000000000005', 'true_false', 'يقف سياج في طريق اللاما.', 1)
on conflict (id) do nothing;

insert into public.answer_choices (id, question_id, label, position) values
  ('ac000000-0000-0000-0000-000000000011', '9e000000-0000-0000-0000-000000000001', 'Lions', 0),
  ('ac000000-0000-0000-0000-000000000012', '9e000000-0000-0000-0000-000000000001', 'Elephants', 1),
  ('ac000000-0000-0000-0000-000000000013', '9e000000-0000-0000-0000-000000000001', 'Giraffes', 2),
  ('ac000000-0000-0000-0000-000000000021', '9e000000-0000-0000-0000-000000000002', 'Their big ears', 0),
  ('ac000000-0000-0000-0000-000000000022', '9e000000-0000-0000-0000-000000000002', 'Their loud voices', 1),
  ('ac000000-0000-0000-0000-000000000023', '9e000000-0000-0000-0000-000000000002', 'Their really long trunks', 2),
  ('ac000000-0000-0000-0000-000000000024', '9e000000-0000-0000-0000-000000000002', 'Their speed', 3),
  ('ac000000-0000-0000-0000-000000000031', '9e000000-0000-0000-0000-000000000003', 'True', 0),
  ('ac000000-0000-0000-0000-000000000032', '9e000000-0000-0000-0000-000000000003', 'False', 1),
  ('ac000000-0000-0000-0000-000000000041', '9e000000-0000-0000-0000-000000000004', 'Slow animations', 0),
  ('ac000000-0000-0000-0000-000000000042', '9e000000-0000-0000-0000-000000000004', 'Notches and system bars', 1),
  ('ac000000-0000-0000-0000-000000000051', '9e000000-0000-0000-0000-000000000005', 'True', 0),
  ('ac000000-0000-0000-0000-000000000052', '9e000000-0000-0000-0000-000000000005', 'False', 1),
  ('ac000000-0000-0000-0000-000000000061', '9e000000-0000-0000-0000-000000000006', 'لاما', 0),
  ('ac000000-0000-0000-0000-000000000062', '9e000000-0000-0000-0000-000000000006', 'أرنب', 1),
  ('ac000000-0000-0000-0000-000000000063', '9e000000-0000-0000-0000-000000000006', 'فيل', 2),
  ('ac000000-0000-0000-0000-000000000071', '9e000000-0000-0000-0000-000000000007', 'صحيح', 0),
  ('ac000000-0000-0000-0000-000000000072', '9e000000-0000-0000-0000-000000000007', 'خطأ', 1)
on conflict (id) do nothing;

insert into public.answer_keys (question_id, choice_id) values
  ('9e000000-0000-0000-0000-000000000001', 'ac000000-0000-0000-0000-000000000012'),
  ('9e000000-0000-0000-0000-000000000002', 'ac000000-0000-0000-0000-000000000023'),
  ('9e000000-0000-0000-0000-000000000003', 'ac000000-0000-0000-0000-000000000031'),
  ('9e000000-0000-0000-0000-000000000004', 'ac000000-0000-0000-0000-000000000042'),
  ('9e000000-0000-0000-0000-000000000005', 'ac000000-0000-0000-0000-000000000051'),
  ('9e000000-0000-0000-0000-000000000006', 'ac000000-0000-0000-0000-000000000061'),
  ('9e000000-0000-0000-0000-000000000007', 'ac000000-0000-0000-0000-000000000071')
on conflict (question_id) do nothing;

-- Phase 6: a course with a trailer and a separate quiz, and a course that is
-- open for 7 days from the first time this file runs.
update public.courses set trailer_video_id = 'b_sQ9bMltGU'
where id = 'c0000000-0000-0000-0000-000000000001' and trailer_video_id is null;

update public.courses set open_days = 7, closes_at = now() + interval '7 days'
where id = 'c0000000-0000-0000-0000-000000000003' and open_days is null;

insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('1e000000-0000-0000-0000-000000000011', '5ec00000-0000-0000-0000-000000000001', 'Test yourself', null, 3)
on conflict (id) do nothing;

insert into public.questions (id, lesson_id, type, prompt, position) values
  ('9e000000-0000-0000-0000-000000000008', '1e000000-0000-0000-0000-000000000011', 'multiple_choice', 'Which widget makes a child fill the free space in a Row?', 0),
  ('9e000000-0000-0000-0000-000000000009', '1e000000-0000-0000-0000-000000000011', 'true_false', 'Wrap starts a new line when its children do not fit.', 1)
on conflict (id) do nothing;

insert into public.answer_choices (id, question_id, label, position) values
  ('ac000000-0000-0000-0000-000000000081', '9e000000-0000-0000-0000-000000000008', 'SafeArea', 0),
  ('ac000000-0000-0000-0000-000000000082', '9e000000-0000-0000-0000-000000000008', 'Expanded', 1),
  ('ac000000-0000-0000-0000-000000000083', '9e000000-0000-0000-0000-000000000008', 'Center', 2),
  ('ac000000-0000-0000-0000-000000000091', '9e000000-0000-0000-0000-000000000009', 'True', 0),
  ('ac000000-0000-0000-0000-000000000092', '9e000000-0000-0000-0000-000000000009', 'False', 1)
on conflict (id) do nothing;

insert into public.answer_keys (question_id, choice_id) values
  ('9e000000-0000-0000-0000-000000000008', 'ac000000-0000-0000-0000-000000000082'),
  ('9e000000-0000-0000-0000-000000000009', 'ac000000-0000-0000-0000-000000000091')
on conflict (question_id) do nothing;
