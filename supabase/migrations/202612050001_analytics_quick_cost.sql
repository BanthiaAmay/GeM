-- Adds a single-field quick cost column to tender_analytics_data.
-- The Financial tab's quick-input popup stores the total cost here when
-- the user enters SP + CP directly, without filling the 10-field breakdown.
-- _totalCost() uses this value only when the detail fields are all zero.
ALTER TABLE public.tender_analytics_data
  ADD COLUMN IF NOT EXISTS quick_total_cost numeric;
