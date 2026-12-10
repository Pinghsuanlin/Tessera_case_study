-- ERROR: once the CFO certifies a value, no code change may silently move it.
select q.period_end, q.nrr, c.value as certified_value
from {{ ref('nrr_quarterly') }} as q
inner join {{ ref('certified_metric_values') }} as c
    on c.metric = 'nrr'
   and c.period_end = q.period_end
   and c.definition_version = q.definition_version
where abs(q.nrr - c.value) > 0.00005
