-- The owner's courses, made from public YouTube playlists.
-- Run it with the ID of the account that shall own them. Safe to run again.
--
--   psql -v creator=USER_ID -f supabase/owner_courses.sql

begin;
insert into public.courses (id, creator_id, title, description, language, status, published_at, estimated_minutes) values
  ('521c51e2-5d8a-44e8-8f14-f7043421f6b7', :'creator', 'صفوة الفوائد', 'سلسلة دروس لأحمد السيد في أبواب العلم والإيمان والعمل.', 'ar', 'published', now() - interval '0 minutes', 930),
  ('2958e17c-ef4e-40bf-81c1-b5be2373a152', :'creator', 'سير الصحابة', 'مقاطع قصيرة لأحمد السيد عن سير الصحابة رضي الله عنهم.', 'ar', 'published', now() - interval '1 minutes', 100),
  ('33cd6709-12ca-405e-854b-6981197df260', :'creator', 'مدرسة القصص', 'دروس لعلاء حامد مع سورة القصص.', 'ar', 'published', now() - interval '2 minutes', 810),
  ('1a99d3d3-887c-4aef-8dc8-9b335c19c025', :'creator', 'مدرسة الأحزاب', 'دروس لعلاء حامد مع سورة الأحزاب.', 'ar', 'published', now() - interval '3 minutes', 720),
  ('9cea30aa-0b23-43e2-8f81-4806dc4e0008', :'creator', 'أين الطريق', 'لقاءان لأحمد الهاجري.', 'ar', 'published', now() - interval '4 minutes', 180),
  ('cce6eca3-c3d8-44cb-8591-d03ceb8e082c', :'creator', 'سورة الأحزاب: تأملات في آيات', 'تأملات لأحمد الهاجري في سورة الأحزاب.', 'ar', 'published', now() - interval '5 minutes', 300)
on conflict (id) do update set creator_id = excluded.creator_id,
  estimated_minutes = coalesce(courses.estimated_minutes, excluded.estimated_minutes);

insert into public.sections (id, course_id, title, position) values
  ('3f999586-1e99-4736-8e05-1db9e8f96372', '521c51e2-5d8a-44e8-8f14-f7043421f6b7', 'الدروس', 0),
  ('40145b8d-18d1-4e6f-8641-cf2f2059032c', '2958e17c-ef4e-40bf-81c1-b5be2373a152', 'الدروس', 0),
  ('06de9402-f8f5-4e1a-80ba-eb98aada2862', '33cd6709-12ca-405e-854b-6981197df260', 'الدروس', 0),
  ('fde44afb-e308-4a22-804a-201c8e5f7054', '1a99d3d3-887c-4aef-8dc8-9b335c19c025', 'الدروس', 0),
  ('7fa424a7-7bfd-471d-80ba-61c70a6a992b', '9cea30aa-0b23-43e2-8f81-4806dc4e0008', 'الدروس', 0),
  ('fcaf6fe8-0673-422c-87f9-b0ef224bc95f', 'cce6eca3-c3d8-44cb-8591-d03ceb8e082c', 'الدروس', 0)
on conflict (id) do nothing;

insert into public.lessons (id, section_id, title, youtube_video_id, position) values
  ('dfde0fda-d90e-4a15-8516-45563af1dfb4', '3f999586-1e99-4736-8e05-1db9e8f96372', 'تشويقة السلسلة', '7xRvkC3iO_c', 0),
  ('0ca7c4be-ce92-4946-8bcb-aa1b500bc523', '3f999586-1e99-4736-8e05-1db9e8f96372', '01: مركزية العلم بالله، وفضل القرآن', '1g-hq8KpYG0', 1),
  ('6080eb8c-3efb-43e3-8db3-5a5d364572d2', '3f999586-1e99-4736-8e05-1db9e8f96372', '02: تحقيق العبودية لله وحده، وتعظيم هدي النبي ﷺ', '1BtPtRm0sxI', 2),
  ('9165fac9-a60e-4ef9-883a-91ec619a1441', '3f999586-1e99-4736-8e05-1db9e8f96372', '03: الفوائد العقدية، وتعزيز اليقين بوجود الله وكماله', 'OOGsfALVMg8', 3),
  ('4bddb0a1-e577-44e2-82d8-b4115cde7a37', '3f999586-1e99-4736-8e05-1db9e8f96372', '04: دلائل نبوة النبي ﷺ، وحجية السنة', 'nsP94wnLaik', 4),
  ('34d24ad2-08b6-4606-87a9-4a18dcf2db51', '3f999586-1e99-4736-8e05-1db9e8f96372', '05: فضل الجهاد في سبيل الله، والسنن الإلهية', 'x4H1bzyGBSM', 5),
  ('1c91cc22-f3f0-4790-8282-8d12e88b565e', '3f999586-1e99-4736-8e05-1db9e8f96372', '06: هيمنة الإسلام على السياسة ووجوب الحكم بالشريعة (1)', 'TQq9R9a0aPI', 6),
  ('f47cbaa1-3877-4f92-87c3-44ad480b89d1', '3f999586-1e99-4736-8e05-1db9e8f96372', '07: هيمنة الإسلام على السياسة ووجوب الحكم بالشريعة (2)', 'NHH4ZGmjSPY', 7),
  ('107b57b6-0c9c-4646-8880-3536039d7324', '3f999586-1e99-4736-8e05-1db9e8f96372', '08: هيمنة الإسلام على السياسة ووجوب الحكم بالشريعة (3)', 'CW1IdSagLdQ', 8),
  ('a01c56da-c64e-41ad-8bf1-5941ef5b1ba8', '3f999586-1e99-4736-8e05-1db9e8f96372', '09: التحذير من البدع والنهي عن الإحداث في الدين', 'XuvYxsTLBtA', 9),
  ('7a0ef863-a28b-47de-8c39-ca8b746a3378', '3f999586-1e99-4736-8e05-1db9e8f96372', '11: فضل الصحابة ومكانتهم واتباع علومهم (1)', 'XbJzspnWX3M', 10),
  ('023baf16-0e7d-438f-8399-b5c70c10d2bb', '3f999586-1e99-4736-8e05-1db9e8f96372', '12: فضل الصحابة ومكانتهم واتباع علومهم (2)', 'cxEu87tTnZw', 11),
  ('0b04dd42-fcc6-46f9-8b20-e82ec863c1a6', '3f999586-1e99-4736-8e05-1db9e8f96372', '13: العلم وآدابه والفوائد منه والعمل به (1)', 'QLBjWlEvus0', 12),
  ('7e9ecaec-a71f-4ac4-87f8-708e9f116411', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '01: عامر بن أبي البكير وإخوانه', 'yYmnFz7YPXU', 0),
  ('2ad7a3b8-5423-4f68-8cc2-a4d18764b813', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '02: أسيد بن الحضير', 'yE8BZKIRnKU', 1),
  ('c7246e56-280f-4632-87c0-0143fce6bf1f', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '03: أبو الهيثم التيهان', 'ptalbamSMb4', 2),
  ('16eb152a-5e74-496a-80f2-9ad177cb387d', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '04: زيد بن الخطاب', 'Oj9E7jcVqwg', 3),
  ('3b430a53-bfce-4e68-80ee-37d44bc19b27', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '05: أم أيمن', 'ErUJGhUgmqY', 4),
  ('1b011d01-8415-4270-88e6-317ceffaa339', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '06: خالد بن سعيد بن العاص', 'eSxpmbt_-JA', 5),
  ('8f6d8de8-fa35-45aa-8abc-55b3494689aa', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '07: ثابت بن قيس', 'mZaQIlvG6Jk', 6),
  ('0c3030f5-293f-48b6-8cf7-095b68df62f4', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '08: عبد الله بن سهيل', '_b--Ntb2Jis', 7),
  ('acf7ae70-eb99-4191-849a-eafb4545df25', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '09: عقبة بن عامر بن نابئ', 'hTvRYdJmPyg', 8),
  ('1742d70e-3577-41cb-8aa4-763728e6f284', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '10: أبي بن كعب', 'PG3VLsbBtu0', 9),
  ('baee40b8-361e-4df8-8cfd-576af1126af7', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '11: أبو عبيدة', 'ejcCP9C1X4I', 10),
  ('149f2141-de5e-448a-8221-50ef37012bc5', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '12: معن بن عدي', 'tOeNWEj2wYI', 11),
  ('0ac6a31f-e5b4-4347-8960-93fef0883eb8', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '13: أبو دجانة', 'qyYBxBmpd8k', 12),
  ('70e971d8-f358-4bb4-868f-56f50c1f56f9', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '14: عمارة بن حزم', 'QY1dPSo0-To', 13),
  ('c9158a5e-ba38-4dbd-8a23-414208c2016b', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '15: معاذ بن جبل', 'lho4hMCh9fE', 14),
  ('2915a30d-cd17-4238-8aa1-d911cb2b85ea', '40145b8d-18d1-4e6f-8641-cf2f2059032c', '16: النعمان بن مقرن', 'GKxYOILuBYE', 15),
  ('5aea66a2-0ac7-47a2-8f52-d94588d43be1', '06de9402-f8f5-4e1a-80ba-eb98aada2862', '01: الرضيع والمعجزة', 'unb87esIHXs', 0),
  ('21bd6dd2-9cca-4458-855c-654c75a607bb', '06de9402-f8f5-4e1a-80ba-eb98aada2862', '02: فؤاد أم موسى', 'RsaSkAG_G94', 1),
  ('d27c2fd4-e3a3-4831-8ae2-11c47b865f4a', '06de9402-f8f5-4e1a-80ba-eb98aada2862', '03: زواج موسى عليه السلام', '9Q2Gq2ddxNs', 2),
  ('926fa250-bf3b-4bee-87ea-6200f94202c5', '06de9402-f8f5-4e1a-80ba-eb98aada2862', '04: أسطورة الرجل الشهم', 'wYw11rkgCtI', 3),
  ('7375cd55-5c1c-4e88-8085-9ca7c65ff869', '06de9402-f8f5-4e1a-80ba-eb98aada2862', '05: مواجهة فرعون', 'xQKwnK_VJp0', 4),
  ('eeb07e4a-54ba-4104-87d8-c75c676ab854', '06de9402-f8f5-4e1a-80ba-eb98aada2862', '06: أدلة النبوة', 'rVfzFlyems4', 5),
  ('4f523805-37ae-43eb-8e49-92efe37d0f2d', '06de9402-f8f5-4e1a-80ba-eb98aada2862', '07: معوقات الهداية', 'BrmuIbPDwKo', 6),
  ('a9dc35f1-7d5b-4c15-81a1-0acc6f52f7a0', '06de9402-f8f5-4e1a-80ba-eb98aada2862', '08: أغنى رجل في التاريخ', 'yDZbv1kfnKs', 7),
  ('cc55c3d0-5db0-49ed-82fe-404bcde5562c', '06de9402-f8f5-4e1a-80ba-eb98aada2862', '09: هل أنت قارون؟', '-HywnPrJcRA', 8),
  ('4a34dd29-e892-45f3-8158-df5b296be33d', 'fde44afb-e308-4a22-804a-201c8e5f7054', 'مدرسة حب النبي ﷺ (الآيات 1 - 6)', '1EOWvuIPtSc', 0),
  ('06f16049-4cfb-41ce-8b75-2318af9788ff', 'fde44afb-e308-4a22-804a-201c8e5f7054', 'غزوة الأحزاب من منظور القرآن (الآيات 7 - 17)', 'u70T5wKEptk', 1),
  ('7814e1c4-2f4c-46ff-89ed-ffaa94f54a4b', 'fde44afb-e308-4a22-804a-201c8e5f7054', 'هل أنت منافق؟ (الآيات 18 - 24)', '12oDKaxul_Y', 2),
  ('0526629f-9e88-4fb3-80d8-850ffca31a78', 'fde44afb-e308-4a22-804a-201c8e5f7054', 'بنو قريظة وتخيير الزوجات (الآيات 25 - 33)', 'VdGgX0zC3Oc', 3),
  ('fbe65483-8737-42a8-8a0d-4238635b267c', 'fde44afb-e308-4a22-804a-201c8e5f7054', 'وللنساء أحزاب (الآيات 32 - 35)', 'NxsCZEt6PGU', 4),
  ('fbd7ae33-98ba-4b9d-8e8d-fbd8dbd805d1', 'fde44afb-e308-4a22-804a-201c8e5f7054', 'زواج من السماء (الآيات 36 - 48)', 'jkpRg4pc4zk', 5),
  ('c9181065-74de-4428-8aaa-c260f168ad05', 'fde44afb-e308-4a22-804a-201c8e5f7054', 'الطلاق الجميل (الآيات 49 - 52)', 'Xz6Q6-22_nY', 6),
  ('10dc8862-08ae-4f9d-8225-f7f650539fdc', 'fde44afb-e308-4a22-804a-201c8e5f7054', 'مدرسة الأدب والعفة (الآيات 53 - 58)', 'lAx-D9gbDGY', 7),
  ('b8282579-a1b6-4889-8991-51178fcc8d85', 'fde44afb-e308-4a22-804a-201c8e5f7054', 'حجابك أمانة (الآيات 59 - 73)', '-xGJiwl8L2s', 8),
  ('3096052e-57f0-4ec2-8e4c-e101933b86b1', '7fa424a7-7bfd-471d-80ba-61c70a6a992b', 'اللقاء الأول', '6-LTgxDIjFw', 0),
  ('5d13cbc1-37ee-4bd8-8bd0-90e99feb0bea', '7fa424a7-7bfd-471d-80ba-61c70a6a992b', 'اللقاء الثاني', 'KQ-oHRS198A', 1),
  ('11611d58-65b5-46f3-812c-07e7c269bd82', 'fcaf6fe8-0673-422c-87f9-b0ef224bc95f', 'الدرس 01', 'kVb1hLXEVUU', 0),
  ('ae01dbe4-e39d-4087-8e92-570ddd96719c', 'fcaf6fe8-0673-422c-87f9-b0ef224bc95f', 'الدرس 02', 'Uu0xxF1lCtA', 1),
  ('80192dce-aeaf-41fe-88a7-898cb37cc776', 'fcaf6fe8-0673-422c-87f9-b0ef224bc95f', 'الدرس 03', 'wnViskAoyZc', 2),
  ('ea725380-e7f7-4d6d-80f2-f692dea2aa81', 'fcaf6fe8-0673-422c-87f9-b0ef224bc95f', 'الدرس 04', 'JniFR6Z7AsY', 3),
  ('89dfe6a3-f0a0-4b56-8fed-fa72daf8cb49', 'fcaf6fe8-0673-422c-87f9-b0ef224bc95f', 'الدرس 05', 'k3SuoYKJy58', 4),
  ('90398f47-51cb-4b44-85f8-016468204a3c', 'fcaf6fe8-0673-422c-87f9-b0ef224bc95f', 'الدرس 06', 'Qjgcex5SxJ0', 5),
  ('c8baa10e-1ff9-4837-890e-0febfce006d4', 'fcaf6fe8-0673-422c-87f9-b0ef224bc95f', 'الدرس 07', 'NipIeGBuKU8', 6),
  ('eb1b8eaa-3a1b-4200-815b-df2d994f341f', 'fcaf6fe8-0673-422c-87f9-b0ef224bc95f', 'الدرس 08', 'fycxe_b7Cz0', 7),
  ('54160a0f-fcad-42c7-892b-2cec8bdf3fe2', 'fcaf6fe8-0673-422c-87f9-b0ef224bc95f', 'الدرس 09', 'EB36NcYglNU', 8),
  ('9f5bdf77-6c2a-4bca-8ab3-7ead6bf24021', 'fcaf6fe8-0673-422c-87f9-b0ef224bc95f', 'الدرس 10', '2s9w5ZJnzPA', 9)
on conflict (id) do nothing;
commit;
