-- Live lines only (a deleted line keeps its last image, which was valid when it existed).
-- Returns lines whose numbers cannot be right.
select order_id, line_number, quantity, unit_price, discount
from {{ ref('cdc_order_lines_current') }}
where not is_deleted
  and (quantity <= 0 or unit_price < 0 or discount < 0 or discount > 1)
