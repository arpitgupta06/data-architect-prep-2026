use role accountadmin;

-- Whole trial: warehouses stop near 80 credits (~$240), leaving ~$160 for AI, serverless and storage
create resource monitor if not exists rm_trial with
  credit_quota = 80 frequency = never start_timestamp = immediately
  triggers on 50 percent do notify
           on 75 percent do notify
           on 90 percent do suspend
           on 100 percent do suspend_immediate;
alter account set resource_monitor = rm_trial;

-- Per day: one forgotten session cannot cost more than about 5 credits
create resource monitor if not exists rm_daily with
  credit_quota = 5 frequency = daily start_timestamp = immediately
  triggers on 90 percent do suspend
           on 100 percent do suspend_immediate;
alter warehouse wh_revision set
  resource_monitor = rm_daily
  statement_timeout_in_seconds = 600;   -- the default is 2 days

-- Alerts for what monitors cannot see: AI and serverless
call snowflake.local.account_root_budget!activate();
call snowflake.local.account_root_budget!set_spending_limit(70);

-- Set email alert on budget
call snowflake.local.account_root_budget!set_email_notifications('mail@arpitgupta.me');
call snowflake.local.account_root_budget!set_notification_threshold(100);

-- Set 'WH_REVISION' as a default warehouse for user arpitgupta
alter warehouse compute_wh set auto_suspend = 60 auto_resume = false;
alter user arpitgupta set default_warehouse = 'WH_REVISION';
show warehouses;   -- if COMPUTE_WH shows STARTED, run the next line

select start_time::date as day, service_type, name, round(sum(credits_used), 3) as credits
from snowflake.account_usage.metering_history
where start_time >= dateadd(day, -7, current_date)
group by all
order by day desc, credits desc;