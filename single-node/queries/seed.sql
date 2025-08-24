-- ============================================
-- Seed + mutate data across 5 tables
-- ============================================

-- Accounts (100 rows)
insert into src.accounts (id, email, full_name, created_at)
select
  gen_random_uuid(),
  format('acct%04s@example.com', gs::text),
  format('Account %04s', gs::text),
  now() - (gs || ' minutes')::interval
from generate_series(1, 100) gs;

-- Sessions (1–3 per account)
insert into src.sessions (id, account_id, started_at, ended_at, ip_address, user_agent)
select
  gen_random_uuid(),
  a.id,
  now() - (random()*'7 days'::interval),
  case when random() < 0.5 then now() - (random()*'1 days'::interval) end,
  format('%s.%s.%s.%s',
         (10+floor(random()*200))::int,
         (10+floor(random()*200))::int,
         (10+floor(random()*200))::int,
         (10+floor(random()*200))::int),
  (array['Chrome','Firefox','Safari','Edge'])[ceil(random()*4)] || ' on ' ||
  (array['Windows','macOS','Linux','Android','iOS'])[ceil(random()*5)]
from src.accounts a
cross join generate_series(1, (1 + floor(random()*3))::int);

-- Subscriptions (0–2 per account)
insert into src.subscriptions (id, account_id, plan_code, status, started_at, canceled_at)
select
  gen_random_uuid(),
  a.id,
  (array['basic','pro','team'])[ceil(random()*3)],
  (array['active','paused','canceled'])[ceil(random()*3)],
  now() - (random()*'30 days'::interval),
  case when random() < 0.2 then now() - (random()*'10 days'::interval) end
from src.accounts a
cross join generate_series(1, (floor(random()*3))::int);  -- 0,1,2 subs

-- Invoices (~2 per account)
insert into src.invoices (id, account_id, amount_cents, currency, status, issued_at, due_at)
select
  gen_random_uuid(),
  a.id,
  (random()*9000 + 1000)::bigint,
  'USD',
  (array['draft','open','paid','void'])[ceil(random()*4)],
  now() - (random()*'20 days'::interval),
  now() + (random()*'10 days'::interval)
from src.accounts a
cross join generate_series(1,2);

-- Payments (about 80% of eligible invoices)
insert into src.payments (id, invoice_id, amount_cents, method, status, paid_at)
select
  gen_random_uuid(),
  i.id,
  i.amount_cents,
  (array['card','bank','wallet'])[ceil(random()*3)],
  case when i.status='paid' then 'succeeded'
       when random() < 0.7 then 'pending'
       else 'failed' end,
  case when i.status='paid' or random() < 0.4 then now() - (random()*'3 days'::interval) end
from src.invoices i
where i.status <> 'void' and random() < 0.8;

-- ============================================
-- UPDATES
-- ============================================

-- End oldest open sessions
update src.sessions
set ended_at = greatest(started_at + interval '5 minutes', now() - interval '1 minute')
where ended_at is null
  and account_id in (select id from src.accounts order by created_at limit 10);

-- Pause some active subscriptions
update src.subscriptions
set status = 'paused'
where status = 'active'
  and account_id in (select id from src.accounts order by created_at limit 15);

-- Mark some open invoices as paid
update src.invoices
set status = 'paid',
    due_at = null
where status = 'open'
  and account_id in (select id from src.accounts order by created_at limit 20)
  and random() < 0.6;

-- Create payments for newly paid invoices
insert into src.payments (id, invoice_id, amount_cents, method, status, paid_at)
select
  gen_random_uuid(),
  i.id,
  i.amount_cents,
  (array['card','bank','wallet'])[ceil(random()*3)],
  'succeeded',
  now()
from src.invoices i
left join src.payments p on p.invoice_id = i.id and p.status='succeeded'
where i.status='paid' and p.invoice_id is null;

-- Flip some failed/pending payments to succeeded
update src.payments
set status = 'succeeded',
    paid_at = coalesce(paid_at, now())
where status in ('failed','pending')
  and invoice_id in (select id from src.invoices where status='paid' order by issued_at desc limit 30)
  and random() < 0.5;

-- ============================================
-- DELETES
-- ============================================

delete from src.sessions
where id in (select id from src.sessions order by started_at limit 5);

delete from src.subscriptions
where id in (select id from src.subscriptions order by started_at limit 5);

delete from src.payments
where id in (select id from src.payments order by random() limit 5);

delete from src.invoices
where id in (select id from src.invoices order by issued_at limit 3);

delete from src.accounts
where id in (select id from src.accounts order by created_at limit 2);

-- Handy counts
select
  (select count(*) from src.accounts)      as accounts_cnt,
  (select count(*) from src.sessions)      as sessions_cnt,
  (select count(*) from src.subscriptions) as subscriptions_cnt,
  (select count(*) from src.invoices)      as invoices_cnt,
  (select count(*) from src.payments)      as payments_cnt;