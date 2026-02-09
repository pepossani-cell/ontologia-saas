with
    pos_transactions_agg as (

        select
            clinic_id,

            sum(gross_amount) as total_transacted_amount,
            sum(
                case
                    when date_trunc('month', transaction_created_at) = date_trunc('month', current_date)
                then gross_amount 
                else 0
            end
            ) as transacted_amount_current_month,

            sum(
                case
                    when
                        date_trunc('month', transaction_created_at)
                        = date_trunc('month', current_date - interval '1 month')
                    then gross_amount
                    else 0
                end
            ) as transacted_amount_previous_month,

            sum(
                case
                    when
                        date_trunc('month', transaction_created_at)
                        = date_trunc('month', current_date - interval '2 month')
                    then gross_amount
                    else 0
                end
            ) as transacted_amount_two_months_ago,

            sum(
                case
                    when
                        date_trunc('month', transaction_created_at)
                        = date_trunc('month', current_date - interval '3 month')
                    then gross_amount
                    else 0
                end
            ) as transacted_amount_three_months_ago,

            min(transaction_created_at) as first_pos_transaction_at,
            min(case when is_activation_transaction then transaction_created_at else null end) as pos_activation_transaction_at,
            max(transaction_created_at) as last_pos_transaction_at,

        from CAPIM_DATA.intermediate.int_def_capim_pos_transactions
        where is_transaction_approved
        group by 1

    ),
    tag_agg as (

        select
            clinic_id,

            /* Most Recent Settlement Date */
            max(case when is_capim_pos = true then settlement_date end) as most_recent_tag_settlement_date_in_capim_pos,
            max(case when is_capim_pos = false then settlement_date end) as most_recent_tag_settlement_date_not_in_capim_pos,

            /* Transacted Amount */
            sum(
                case
                    when
                        date_trunc('month', settlement_date) = date_trunc('month', current_date)
                        and is_capim_pos = true
                    then amount / 100.0
                    else 0
                end
            ) as transacted_tag_amount_current_month_in_capim_pos,

            sum(
                case
                    when
                        date_trunc('month', settlement_date)
                        = date_trunc('month', current_date - interval '1 month')
                        and is_capim_pos = true
                    then amount / 100.0
                    else 0
                end
            ) as transacted_tag_amount_previous_month_in_capim_pos,

            sum(
                case
                    when
                        date_trunc('month', settlement_date)
                        = date_trunc('month', current_date - interval '2 month')
                        and is_capim_pos = true
                    then amount / 100.0
                    else 0
                end
            ) as transacted_tag_amount_two_months_ago_in_capim_pos,

            sum(
                case
                    when
                        date_trunc('month', settlement_date)
                        = date_trunc('month', current_date - interval '3 month')
                        and is_capim_pos = true
                    then amount / 100.0
                    else 0
                end
            ) as transacted_tag_amount_three_months_ago_in_capim_pos,

            sum(
                case
                    when
                        date_trunc('month', settlement_date) = date_trunc('month', current_date)
                        and is_capim_pos = false
                    then amount / 100.0
                    else 0
                end
            ) as transacted_tag_amount_current_month_not_in_capim_pos,

            sum(
                case
                    when
                        date_trunc('month', settlement_date)
                        = date_trunc('month', current_date - interval '1 month')
                        and is_capim_pos = false
                    then amount / 100.0
                    else 0
                end
            ) as transacted_tag_amount_previous_month_not_in_capim_pos,

            sum(
                case
                    when
                        date_trunc('month', settlement_date)
                        = date_trunc('month', current_date - interval '2 month')
                        and is_capim_pos = false
                    then amount / 100.0
                    else 0
                end
            ) as transacted_tag_amount_two_months_ago_not_in_capim_pos,

            sum(
                case
                    when
                        date_trunc('month', settlement_date)
                        = date_trunc('month', current_date - interval '3 month')
                        and is_capim_pos = false
                    then amount / 100.0
                    else 0
                end
            ) as transacted_tag_amount_three_months_ago_not_in_capim_pos

        from CAPIM_DATA.source_staging.source_tag_receivables_agendas
        group by 1

    ),
    pos_orders_agg as (

        select 

            /* POS Order Information */
            clinic_id, 
            capim_score,
            monthly_billing,
            clinic_income_range,
            clinic_income_numeric_upper,
            card_monthly_billing,
            clinic_card_income_range,
            card_income_numeric_upper,
            
            /* Number of POS Orders */
            count(pos_order_id) as n_pos_orders,
            count_if(pos_order_status = 'delivered') as n_pos_orders_delivered,
            count_if(is_canceled_pos_order = true) as n_pos_orders_canceled,

            /* POS Order Created At */
            min(pos_order_created_at) as first_pos_order_created_at,
            max(pos_order_created_at) as most_recent_pos_order_created_at,

            /* POS Order Sent At */
            min(pos_order_sent_at) as first_pos_order_sent_at,
            max(pos_order_sent_at) as most_recent_pos_order_sent_at,   

            /* POS Order Estimated Delivery Date */
            min(pos_estimated_delivery_date) as first_pos_estimated_delivery_date,
            max(pos_estimated_delivery_date) as most_recent_pos_estimated_delivery_date,   

            /* POS Order Delivered At */
            min(pos_order_delivered_at) as first_pos_order_delivered_at,
            max(pos_order_delivered_at) as most_recent_pos_order_delivered_at,    

            /* POS Order Canceled At */
            min(pos_order_canceled_at) as first_pos_order_canceled_at,
            max(pos_order_canceled_at) as most_recent_pos_order_canceled_at,    

            /* Accreditation Requested At */
            min(accreditation_requested_at) as first_accreditation_requested_at,
            max(accreditation_requested_at) as most_recent_accreditation_requested_at,    

            /* Accreditation Approved At */
            min(accreditation_approved_at) as first_accreditation_approved_at,
            max(accreditation_approved_at) as most_recent_accreditation_approved_at,    

            /* POS Order Accreditation Approved At */
            min(pos_accreditation_approved_at) as first_pos_accreditation_approved_at,
            max(pos_accreditation_approved_at) as most_recent_pos_accreditation_approved_at,    
            
        from CAPIM_DATA.intermediate.int_def_capim_pos_orders
        group by all
    ),
    int_def_capim_pos as (

        select

            /* Primary Key */
            posagg.clinic_id,

            /* Clinic POS Status */
            case
                when 
                    posagg.n_pos_orders = posagg.n_pos_orders_canceled
                then 'canceled'
                
                when 
                    posagg.n_pos_orders_delivered > 0
                    and pos_transactions_agg.pos_activation_transaction_at is not null 
                then 'active'

                when
                    posagg.n_pos_orders_delivered > 0
                    and pos_transactions_agg.pos_activation_transaction_at is null 
                then 'delivered'      

                when 
                    posagg.n_pos_orders > 0 
                    and posagg.first_pos_order_sent_at is not null
                then 'sent'

                when 
                    posagg.n_pos_orders > 0 
                    and posagg.first_pos_order_created_at is not null
                then 'created'
                
            end as z,

            /* POS Aggregations */
            posagg.n_pos_orders,
            posagg.n_pos_orders_delivered,
            posagg.n_pos_orders_canceled,

            /* POS Order Timestamps */
            posagg.first_pos_order_created_at,
            posagg.most_recent_pos_order_created_at,
            posagg.first_pos_order_sent_at,
            posagg.most_recent_pos_order_sent_at,
            posagg.first_pos_estimated_delivery_date,
            posagg.most_recent_pos_estimated_delivery_date,
            posagg.first_pos_order_delivered_at,
            posagg.most_recent_pos_order_delivered_at,
            posagg.first_pos_order_canceled_at,
            posagg.most_recent_pos_order_canceled_at,
            posagg.first_accreditation_requested_at,
            posagg.most_recent_accreditation_requested_at,
            posagg.first_accreditation_approved_at,
            posagg.most_recent_accreditation_approved_at,
            posagg.first_pos_accreditation_approved_at,
            posagg.most_recent_pos_accreditation_approved_at,
            pos_transactions_agg.first_pos_transaction_at,
             pos_transactions_agg.pos_activation_transaction_at,
            pos_transactions_agg.last_pos_transaction_at,

            /* Transactions */
            pos_transactions_agg.total_transacted_amount,
            pos_transactions_agg.transacted_amount_current_month,
            pos_transactions_agg.transacted_amount_previous_month,
            pos_transactions_agg.transacted_amount_two_months_ago,
            pos_transactions_agg.transacted_amount_three_months_ago,
            datediff('day', posagg.first_pos_order_delivered_at, pos_transactions_agg.pos_activation_transaction_at) as days_from_delivery_to_activate,
            datediff('day', pos_transactions_agg.last_pos_transaction_at, current_date) as days_since_last_transaction,

            /* Tag Aggregations */
            tag_agg.most_recent_tag_settlement_date_in_capim_pos,
            tag_agg.transacted_tag_amount_current_month_in_capim_pos,
            tag_agg.transacted_tag_amount_previous_month_in_capim_pos,
            tag_agg.transacted_tag_amount_two_months_ago_in_capim_pos,
            tag_agg.transacted_tag_amount_three_months_ago_in_capim_pos,
            tag_agg.most_recent_tag_settlement_date_not_in_capim_pos,
            tag_agg.transacted_tag_amount_current_month_not_in_capim_pos,
            tag_agg.transacted_tag_amount_previous_month_not_in_capim_pos,
            tag_agg.transacted_tag_amount_two_months_ago_not_in_capim_pos,
            tag_agg.transacted_tag_amount_three_months_ago_not_in_capim_pos,

            /* Accreditation Information */
            posagg.capim_score,
            posagg.monthly_billing,
            posagg.clinic_income_range,
            posagg.clinic_income_numeric_upper,
            posagg.card_monthly_billing,
            posagg.clinic_card_income_range,
            posagg.card_income_numeric_upper

        from pos_orders_agg as posagg
        left join pos_transactions_agg as pos_transactions_agg
            on pos_transactions_agg.clinic_id = posagg.clinic_id
        left join tag_agg
            on tag_agg.clinic_id = posagg.clinic_id

    )
select * from int_def_capim_pos