

with
    performance_search as (
        select
            ticket_id as zendesk_ticket_id,
            boolor_agg(has_collections_search) as has_collections_search,
            boolor_agg(has_cx_search) as has_cx_search
        from CAPIM_DATA.source_staging.source_zendesk_comments
        group by 1
    ),

    aux_int_prep_zendesk_tickets as (

        select distinct
            /* Primary Key */
            t.ticket_id as zendesk_ticket_id,

            /* Foreign keys and IDs */
            t.requester_id as zendesk_requester_id,
            t.assignee_id as zendesk_assignee_id,
            t.group_id as zendesk_group_id,
            t.organization_id as zendesk_organization_id,
            t.requester_id as end_user_id,

            /* Ticket Information */
            o.organization_name,
            case
                when ru.user_type in ('support clinic', 'chatbox')
                then o.external_id
                when ru.user_type = 'support client'
                then ru.external_id
            end as external_id,
            coalesce(ru.user_type, 'unknown') as user_type,
            g.group_name as assigned_group_name,
            au.user_name as agent_name,
            t.channel,
            case
            when t.tags like ('%15_dda%') then '15_dda'
            when t.tags like ('%22_dda%') then '22_dda'
            when t.tags like ('%8_dda%') then '8_dda'
            when t.tags like ('%aditamento%') then 'aditamento'
            when t.tags like ('%atraso_curto') then 'atraso_curto'
            when t.tags like ('%atraso_curto_v1%') then 'atraso_curto_v1'
            when t.tags like ('%black_friday_descontos%') then 'black_friday_descontos'
            when t.tags like ('%black_friday_naofiquedefora%') then 'black_friday_naofiquedefora'
            when t.tags like ('%black_friday_parcela_reduzida%') then 'black_friday_parcela_reduzida'
            when t.tags like ('%campanha_desconto_faixa_acima_90%') then 'campanha_desconto_faixa_acima_90'
            when t.tags like ('%campanha_negativacao') then 'campanha_negativacao'
            when t.tags like ('%campanha_negativacao_ate_quinta%') then 'campanha_negativacao_ate_quinta'
            when t.tags like ('%campanha_negativacao_ultima_chance%') then 'campanha_negativacao_ultima_chance'
            when t.tags like ('%cob_bc_10_dda%') then 'cob_bc_10_dda'
            when t.tags like ('%cob_bc_5_dda%') then 'cob_bc_5_dda'
            when t.tags like ('%cob_bc_lembrete%') then 'cob_bc_lembrete'
            when t.tags like ('%lembrete_no_dia_botao%') then 'lembrete_no_dia_botao'
            when t.tags like ('%lembrete_no_dia_janeiro') then 'lembrete_no_dia_janeiro'
            when t.tags like ('%lembrete_no_dia_janeiro_v3%') then 'lembrete_no_dia_janeiro_v3'
            when t.tags like ('%lembrete_promessa_no_dia%') then 'lembrete_promessa_no_dia'
            when t.tags like ('%lembrete_vencimento_v1%') then 'lembrete_vencimento_v1'
            when t.tags like ('%lembrete_vencimento_v2%') then 'lembrete_vencimento_v2'
            when t.tags like ('%lembrete_vencimento_v3%') then 'lembrete_vencimento_v3'
            when t.tags like ('%lembrete_vencimento_v4%') then 'lembrete_vencimento_v4'
            when t.tags like ('%negativacao_v2%') then 'negativacao_v2'
            when t.tags like ('%negativacao_concluida%') then 'negativacao_concluida'
            when t.tags like ('%negativacao_ultima_chance%') then 'negativacao_ultima_chance'
            when t.tags like ('%negativacao%') then 'negativacao'
            when t.tags like ('%pague_seu_boleto%') then 'pague_seu_boleto'
            when t.tags like ('%pague_seus_boletos_sem_juros_29092023%') then 'pague_seus_boletos_sem_juros_29092023'
            when t.tags like ('%plantao_regularizacao%') then 'plantao_regularizacao'
            when t.tags like ('%promessa_lembrete_botao%') then 'promessa_lembrete_botao'
            when t.tags like ('%regularize_hoje_ofertas_pix_v2%') then 'regularize_hoje_ofertas_pix_v2'
            when t.tags like ('%regularize_hoje_ofertas_pix%') then 'regularize_hoje_ofertas_pix'
            when t.tags like ('%regularize_hoje_ofertas_v8%') then 'regularize_hoje_ofertas_v8'
            when t.tags like ('%regularize_hoje_ofertas_v7%') then 'regularize_hoje_ofertas_v7'
            when t.tags like ('%regularize_hoje_ofertas_v5%') then 'regularize_hoje_ofertas_v5  '
            when t.tags like ('%regularize_hoje_ofertas%') then 'regularize_hoje_ofertas'
            when t.tags like ('%regularize_hoje%') then 'regularize_hoje'
            when t.tags like ('%renegocie_sua_divida%') then 'renegocie_sua_divida'
            when t.tags like ('%ultima_chance_campanha_negativacao%') then 'ultima_chance_campanha_negativacao'
            when t.tags like ('%ultima_chance_negativacao%') then 'ultima_chance_negativacao'
            when t.tags like ('%cob_black_friday_2023_semana_1_v3%') then 'cob_black_friday_2023_semana_1_v3'
            when t.tags like ('%cob_black_friday_2023_semana_2_ate_quinta_v2%') then 'cob_black_friday_2023_semana_2_ate_quinta_v2'
            when t.tags like ('%cob_black_friday_2023_semana_2_sexta_v2%') then 'cob_black_friday_2023_semana_2_sexta_v2'
            when t.tags like ('%cob_black_friday_2023_semana_3_quase_acabando%') then 'cob_black_friday_2023_semana_3_quase_acabando'
            when t.tags like ('%cob_black_friday_2023_semana_3_ultimo_dia%') then 'cob_black_friday_2023_semana_3_ultimo_dia'
            when t.tags like ('%campanha_desconto_vert_1_oferta_v3_black_friday%') then 'campanha_desconto_vert_1_oferta_v3_black_friday'
            when t.tags like ('%campanha_desconto_vert_2_ofertas_v4_black_friday%') then 'campanha_desconto_vert_2_ofertas_v4_black_friday'
            when t.tags like ('%campanha_desconto_vert_3_ofertas_v2_black_friday%') then 'campanha_desconto_vert_3_ofertas_v2_black_friday'
            when t.tags like ('%campanha_desconto_vert_4_ofertas_black_friday%') then 'campanha_desconto_vert_4_ofertas_black_friday'
            when t.tags like ('%campanha_desconto_vert_2_ofertas_v4%') then 'campanha_desconto_vert_2_ofertas_v4'
            when t.tags like ('%campanha_desconto_vert_3_ofertas_v2%') then 'campanha_desconto_vert_3_ofertas_v2'
            when t.tags like ('%campanha_desconto_vert_1_oferta_v3%') then 'campanha_desconto_vert_1_oferta_v3'
            when t.tags like ('%horario_atendimento_ccc%') then 'horario_atendimento_ccc'
            end as droz_template,
            case when droz_template is not null then true else false end as is_ticket_from_template,
            t.type,
            t.subject,
            t.priority,
            t.status,
            t.reason,
            case when t.status in ('solved', 'closed') then true else false end as is_ticket_closed,
            t.tags,
            t.satisfaction_rating,
            t.from_messaging_channel,
            tm.reopens,
            case
                when tm.business_first_reply_time_in_minutes is null then false else true
            end as is_ticket_with_contact,
            p.has_cx_search,
            p.has_collections_search,

            /* Timestamps */
            t.ticket_created_at,
            t.ticket_creation_date,
            date_trunc('month', t.ticket_creation_date) as ticket_creation_month,
            t.ticket_updated_at,
            tm.status_updated_at,
            tm.ticket_assigned_at,
            tm.latest_comment_added_at,
            tm.ticket_solved_at,

            /* Ticket times */
            tm.business_requester_wait_time_in_minutes,
            tm.business_first_reply_time_in_minutes,
            tm.business_full_resolution_time_in_minutes,
            tm.calendar_requester_wait_time_in_minutes,
            tm.calendar_first_reply_time_in_minutes,
            tm.calendar_full_resolution_time_in_minutes,
            datediff('minute', t.ticket_created_at, tm.ticket_assigned_at) as calendar_minutes_to_assignee

        from CAPIM_DATA.source_staging.source_zendesk_tickets as t
        left join CAPIM_DATA.source_staging.source_zendesk_groups as g on g.group_id = t.group_id
        left join CAPIM_DATA.source_staging.source_zendesk_organizations as o on o.organization_id = t.organization_id
        left join CAPIM_DATA.source_staging.source_zendesk_ticket_metrics as tm on tm.ticket_id = t.ticket_id
        left join CAPIM_DATA.intermediate.int_prep_zendesk_users as ru on ru.zendesk_user_id = t.requester_id
        left join CAPIM_DATA.intermediate.int_prep_zendesk_users as au on au.zendesk_user_id = t.assignee_id
        left join performance_search p on p.zendesk_ticket_id = t.ticket_id
    ),

    template_sent_time as (
        select
            a.zendesk_ticket_id,
            date(split_part(split_part(c.body_comment, 'Hora: ', -1), ' ', 1)) as template_sent_date,
            split_part(split_part(c.body_comment, 'Hora: ', -1), ' ', 2) as template_sent_hour
        from aux_int_prep_zendesk_tickets a
        left join CAPIM_DATA.source_staging.source_zendesk_comments c on c.ticket_id = a.zendesk_ticket_id
        where a.is_ticket_from_template and left(c.body_comment, 57) = 'Este atendimento foi iniciado através de um disparo ativo'
    ),

    int_prep_zendesk_tickets as (
        select
            a.*,
            tp.template_sent_date,
            tp.template_sent_hour
        from aux_int_prep_zendesk_tickets a
        left join template_sent_time tp on tp.zendesk_ticket_id = a.zendesk_ticket_id
    )

select *
from int_prep_zendesk_tickets