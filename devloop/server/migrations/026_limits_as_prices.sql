-- Spending caps become prices (credits, 100 to the dollar) instead of the
-- real AI cost: a cap set before keeps the same meaning in real cost.
UPDATE account_limits SET session_usd = round((session_usd * 1.3)::numeric, 2), daily_usd = round((daily_usd * 1.3)::numeric, 2), monthly_usd = round((monthly_usd * 1.3)::numeric, 2);
