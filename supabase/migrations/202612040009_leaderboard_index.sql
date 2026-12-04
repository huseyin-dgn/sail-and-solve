create index if not exists ranked_best_order on app_private.ranked_best
 (policy,score desc,achieved_at,owner);
