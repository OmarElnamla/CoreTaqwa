-- Videos come from YouTube or Google Drive, not as uploads (FR-66). Videos that
-- were uploaded before stay and still play.
update storage.buckets
set allowed_mime_types = array['application/pdf', 'audio/mpeg', 'audio/mp4', 'image/png']
where id = 'course-files';
