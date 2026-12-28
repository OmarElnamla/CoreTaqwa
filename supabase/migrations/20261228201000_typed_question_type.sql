-- Phase 7: a question whose answer the learner types. Alone in this file,
-- because Postgres cannot use a new enum value in the same transaction.
alter type public.question_type add value 'typed';
