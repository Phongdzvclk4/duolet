-- Keep the table constraint aligned with the registration trigger's UTC+7 day.
alter table public.profiles drop constraint profiles_birthday_check;
alter table public.profiles add constraint profiles_birthday_check
  check(birthday >= date '1900-01-01' and birthday <= (now() at time zone 'Asia/Ho_Chi_Minh')::date);
