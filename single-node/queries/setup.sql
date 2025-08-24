create schema if not exists src;

create database analytics;

-- 1) accounts
create table src.accounts (
  id          uuid primary key,
  email       text not null,
  full_name   text,
  created_at  timestamptz not null default now()
);

-- 2) sessions
create table src.sessions (
  id          uuid primary key,
  account_id  uuid not null,
  started_at  timestamptz not null default now(),
  ended_at    timestamptz,
  ip_address  text,
  user_agent  text
);

-- 3) subscriptions
create table src.subscriptions (
  id          uuid primary key,
  account_id  uuid not null,
  plan_code   text not null,
  status      text not null,                 -- active|paused|canceled|expired
  started_at  timestamptz not null default now(),
  canceled_at timestamptz
);

-- 4) invoices
create table src.invoices (
  id            uuid primary key,
  account_id    uuid not null,
  amount_cents  bigint not null,
  currency      text not null default 'USD',
  status        text not null,               -- draft|open|paid|void
  issued_at     timestamptz not null default now(),
  due_at        timestamptz
);

-- 5) payments
create table src.payments (
  id            uuid primary key,
  invoice_id    uuid not null,
  amount_cents  bigint not null,
  method        text not null,               -- card|bank|wallet
  status        text not null,               -- pending|succeeded|failed|refunded
  paid_at       timestamptz
);

-- helpful indexes
create index if not exists idx_sessions_account on src.sessions(account_id);
create index if not exists idx_subscriptions_account on src.subscriptions(account_id);
create index if not exists idx_invoices_account on src.invoices(account_id);
create index if not exists idx_payments_invoice on src.payments(invoice_id);