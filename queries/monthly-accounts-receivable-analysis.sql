select
    adb_sub.business_unit_name as "BU name",
    adb_sub.sales_person_name as "Salesman",
    SUM(adb_sub.dinh_muc)/1000 AS "Định mức",
    SUM(coalesce(adb_sub.current_balance, 0))/1000 AS "Công nợ",
    case when extract('month' from cast({{report_to_date}} AS timestamp)) = 1 then 0 else coalesce(round(sum(invoice.total_invoice_amt)/(case when cast({{report_to_date}} AS timestamp)::date = ((date_trunc('month', cast({{report_to_date}} AS timestamp)) + interval '1 month - 1 second'))::date then (extract('month' from cast({{report_to_date}} AS timestamp)) * 1000) else (extract('month' from cast({{report_to_date}} AS timestamp)) * 1000) - 1 end), 2), 0) end as "DTBQ YTD 24",
    case when extract('month' from cast({{report_to_date}} AS timestamp)) = 1 then '0%' else concat(coalesce((round(SUM(adb_sub.current_balance)*100/(sum(invoice.total_invoice_amt)/(case when cast({{report_to_date}} AS timestamp)::date = ((date_trunc('month', cast({{report_to_date}} AS timestamp)) + interval '1 month - 1 second'))::date then extract('month' from cast({{report_to_date}} AS timestamp)) else extract('month' from cast({{report_to_date}} AS timestamp)) - 1 end)))), 0), '%') end as "Tỉ lệ nợ/DTBQ",
    case when sum(adb_sub.current_balance) > sum(adb_sub.dinh_muc) then (sum(adb_sub.current_balance) - sum(adb_sub.dinh_muc))/1000 else 0 end as "Công nợ vượt",
    case when sum(adb_sub.current_balance) > sum(adb_sub.dinh_muc) then concat(round(((sum(adb_sub.current_balance) - sum(adb_sub.dinh_muc))/1000) * 100 / coalesce(nullif(sum(adb_sub.current_balance)/1000, 0), 1)), '%') else '0%' end as "% công nợ vượt",
    sum(adb_sub.exist_bucket) as "Số khách có ĐMCN",
    sum(case when (oldest_debt.age > han_muc) then 1 else 0 end) AS "KH VƯỢT HM",
    case when sum(exist_bucket) > 0 then concat(ROUND((sum(case when (oldest_debt.age > han_muc) then 1 else 0 end)::decimal * 100) / sum(exist_bucket)), '%') else '0%' end AS "% KH VƯỢT HM",
    sum(case when (adb_sub.current_balance > dinh_muc) then 1 else 0 end) AS "KH VƯỢT ĐM",
    case when sum(exist_bucket) > 0 then concat((ROUND((sum(case when (adb_sub.current_balance > dinh_muc) then 1 else 0 end)::decimal * 100) / sum(exist_bucket)))::text, '%') else '0%' end AS "% KH VƯỢT ĐM",
    SUM(age_range_1)/1000 AS "< 8 Ngày",
    SUM(age_range_2)/1000 AS "8 - 15 Ngày",
    SUM(age_range_3)/1000 AS "16 - 30 Ngày",
    SUM(age_range_4)/1000 AS "31 - 45 Ngày",
    SUM(age_range_5)/1000 AS "45 - 60 Ngày",
    SUM(age_range_6)/1000 AS "> 60 Ngày"
FROM (
    SELECT  c.id as customer_id, "c"."code" AS "customer_code", "b"."code" AS "business_unit_code", "b"."name" AS "business_unit_name", "c_o"."name" AS "sales_person_name",  
             sum(case when 0 <= (EXTRACT(DAY FROM cast({{report_to_date}} AS timestamp) - a_d_r.affected_date::timestamptz::date))::int and (EXTRACT(DAY FROM cast({{report_to_date}} AS timestamp) - a_d_r.affected_date::timestamptz::date))::int <= 7 then coalesce(un_ap.un_applied_doc_amt, 0) + a_d_r.doc_balance else 0 end)  as age_range_1,
             sum(case when 8 <= (EXTRACT(DAY FROM cast({{report_to_date}} AS timestamp) - a_d_r.affected_date::timestamptz::date))::int and (EXTRACT(DAY FROM cast({{report_to_date}} AS timestamp) - a_d_r.affected_date::timestamptz::date))::int <= 15 then coalesce(un_ap.un_applied_doc_amt, 0) + a_d_r.doc_balance else 0 end)  as age_range_2,
             sum(case when 16 <= (EXTRACT(DAY FROM cast({{report_to_date}} AS timestamp) - a_d_r.affected_date::timestamptz::date))::int and (EXTRACT(DAY FROM cast({{report_to_date}} AS timestamp) - a_d_r.affected_date::timestamptz::date))::int <= 30 then coalesce(un_ap.un_applied_doc_amt, 0) + a_d_r.doc_balance else 0 end)  as age_range_3,
             sum(case when 31 <= (EXTRACT(DAY FROM cast({{report_to_date}} AS timestamp) - a_d_r.affected_date::timestamptz::date))::int and (EXTRACT(DAY FROM cast({{report_to_date}} AS timestamp) - a_d_r.affected_date::timestamptz::date))::int <= 45 then coalesce(un_ap.un_applied_doc_amt, 0) + a_d_r.doc_balance else 0 end)  as age_range_4,
             sum(case when 46 <= (EXTRACT(DAY FROM cast({{report_to_date}} AS timestamp) - a_d_r.affected_date::timestamptz::date))::int and (EXTRACT(DAY FROM cast({{report_to_date}} AS timestamp) - a_d_r.affected_date::timestamptz::date))::int <= 60 then coalesce(un_ap.un_applied_doc_amt, 0) + a_d_r.doc_balance else 0 end)  as age_range_5,
             sum(case when 61 <= (EXTRACT(DAY FROM cast({{report_to_date}} AS timestamp) - a_d_r.affected_date::timestamptz::date))::int then coalesce(un_ap.un_applied_doc_amt, 0) + a_d_r.doc_balance else 0 end) as age_range_6,
			(case when adl.ar_bucket is null then 0 else (adl.ar_bucket::jsonb->0->>'BucketDay')::decimal end) as han_muc, 
			(case when adl.ar_bucket is null then 0 else (adl.ar_bucket::jsonb->0->>'BucketAmt')::decimal end) as dinh_muc,
			sum(coalesce(un_ap.un_applied_doc_amt, 0) + coalesce(a_d_r.doc_balance, 0)) as current_balance,
			(case when adl.ar_bucket is null then 0 else 1 end) as exist_bucket
    FROM fin."ar_doc_balances" AS "a_d_r" 
	    JOIN core."customers" AS "c" ON "c"."id" = "a_d_r"."customer_id" and "c"."customer_status_code" IN ('IN_USED', 'VERIFIED') and c.code is not null
	    JOIN core."customer_exts" AS "ext" on "c"."id" = "ext"."customer_id" and "ext".is_internal_customer = false
	    JOIN core."customer_business_units" AS "cbu" ON "cbu"."customer_id" = "a_d_r"."customer_id"
	    JOIN core."business_units" AS "b" ON "b"."id" = "cbu"."business_unit_id" and "b".type_code = 'ORGANIZATION'
	    JOIN core."users" AS "c_o" ON "c_o"."id" = "c"."customer_owner_id" and "c_o".status_code = 'A'
	    LEFT JOIN (SELECT sum(aad.applied_doc_amt) as un_applied_doc_amt, "aad"."applied_doc_id" as doc_id 
	        	FROM fin."ar_applied_docs" AS "aad"
		        WHERE aad.created_date::timestamptz > cast({{report_to_date}} AS timestamp)
		            and not exists (SELECT * from fin.ar_doc_balances adb_1 
		                            where adb_1.doc_id = "aad"."applying_doc_id" 
		                                    and adb_1.affected_date::timestamptz <= cast({{report_to_date}} AS timestamp)
		                                    and adb_1."doc_type_code" IN ('PAYMENT', 'CREDIT_MEMO', 'DEBIT_WRITE_OFF')
		                            )
		        GROUP BY "aad"."applied_doc_id") AS "un_ap" 
		    ON ("un_ap"."doc_id" = "a_d_r"."doc_id")
	    LEFT JOIN fin."ar_debt_limits" AS "adl" ON ("a_d_r"."customer_id" = "adl"."obj_id" AND "adl"."obj_type_code" = 'CUSTOMER' AND "adl"."from_date" <= cast({{report_to_date}} AS timestamp) AND "adl"."to_date" >= date_trunc('second', cast({{report_to_date}} AS timestamp))) 
    WHERE "a_d_r"."doc_type_code" IN ('INVOICE', 'DEBIT_MEMO', 'FIN_CHARGE', 'CASH_SALES', 'CREDIT_WRITE_OFF') and a_d_r.affected_date::timestamptz <= cast({{report_to_date}} AS timestamp)
            [[AND b.code = ANY (string_to_array({{bu}}, ','))]]
    GROUP BY adl.ar_bucket, c.id, c.code, b.code, b.name, c_o.name
) as adb_sub
LEFT JOIN (
    SELECT 
        adb.customer_id,
        MAX(
            CASE 
                WHEN adb.applied_date < cast({{report_to_date}} AS timestamp)
                THEN EXTRACT(DAY FROM adb.applied_date - adb.affected_date)
                ELSE EXTRACT(DAY FROM cast({{report_to_date}} AS timestamp) - adb.affected_date) end
        ) AS age
    FROM fin.ar_doc_balances AS adb
    WHERE adb.affected_date <= cast({{report_to_date}} AS timestamp)
      AND (adb.doc_balance > 0 OR adb.applied_date > cast({{report_to_date}} AS timestamp))
      AND adb.doc_type_code IN ('INVOICE', 'DEBIT_MEMO', 'FIN_CHARGE', 'CASH_SALES', 'CREDIT_WRITE_OFF')
    GROUP BY adb.customer_id
) AS oldest_debt ON oldest_debt.customer_id = adb_sub.customer_id
left join  (
    select ii.sold_to_customer_id, sum(ii.total_amount) as total_invoice_amt
    from core.invoices iab 
        join core.invoice_items ii on ii.invoice_id = iab.id
        -- join core.customers as c on iab.sold_to_customer_id = c.id
        join core.customer_exts ce on ce.customer_id = iab.sold_to_customer_id and ce.is_internal_customer = false
    where ii.total_amount > 0 and iab.invoice_status_code in ('COMPLETED', 'PENDING_COMPLETE')
        and (iab.ext_attributes ->> 'TCode') IN ('X01', 'X09')
        and iab.invoice_date <= cast({{report_to_date}} AS timestamp) and EXTRACT(YEAR FROM iab.invoice_date) = EXTRACT(YEAR FROM cast({{report_to_date}} AS timestamp))
    group by ii.sold_to_customer_id
) as invoice on invoice.sold_to_customer_id = adb_sub.customer_id
GROUP BY adb_sub.business_unit_code, ROLLUP(adb_sub.business_unit_name, adb_sub.sales_person_name)
having adb_sub.business_unit_name is not null
order by adb_sub.business_unit_code, adb_sub.sales_person_name desc