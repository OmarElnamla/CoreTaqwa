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
