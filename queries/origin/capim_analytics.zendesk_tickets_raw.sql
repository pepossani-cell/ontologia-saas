with
    prep_zendesk_tickets_raw as (

        select

            /* Primary Key */
            t.ticket_id as zendesk_ticket_id,

            /* Timestamps */
            t.ticket_created_at,
            t.ticket_creation_date,
            t.ticket_updated_at,
            tm.ticket_assigned_at,
            tm.latest_comment_added_at,
            tm.ticket_solved_at,

            /* Tickets Informations */
            t.requester_id as end_user_id,
            uz.external_id as end_user_external_id,
            t.assignee_id as agent_id,
            zu.external_id  as agent_external_id,
            zu.user_name as agent_name,
            t.group_id,
            gp.group_name,
            gp.is_public,
            gp.description,
            gp.default_group,
            gp.group_deleted,
            t.organization_id,
            og.external_id as org_external_id,
            t.channel,
            t.type,
            t.reason,
            t.subject,
            t.priority,
            t.status,
            t.tags,
            t.satisfaction_rating,
            t.from_messaging_channel,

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
                when t.tags like ('%campanha_desconto_quitacao%') then 'campanha_desconto_quitacao'
                when t.tags like ('%campanha_desconto_padrao%') then 'campanha_desconto_padrao'
                when t.tags like ('%campanha_desconto_vert_1_oferta_v3_black_friday%') then 'campanha_desconto_vert_1_oferta_v3_black_friday'
                when t.tags like ('%campanha_desconto_vert_2_ofertas_v4_black_friday%') then 'campanha_desconto_vert_2_ofertas_v4_black_friday'
                when t.tags like ('%campanha_desconto_vert_3_ofertas_v2_black_friday%') then 'campanha_desconto_vert_3_ofertas_v2_black_friday'
                when t.tags like ('%campanha_desconto_vert_4_ofertas_black_friday%') then 'campanha_desconto_vert_4_ofertas_black_friday'
                when t.tags like ('%campanha_desconto_vert_2_ofertas_v4%') then 'campanha_desconto_vert_2_ofertas_v4'
                when t.tags like ('%campanha_desconto_vert_3_ofertas_v2%') then 'campanha_desconto_vert_3_ofertas_v2'
                when t.tags like ('%campanha_desconto_vert_1_oferta_v3%') then 'campanha_desconto_vert_1_oferta_v3'
                when t.tags like ('%campanha_desconto%') then 'campanha_desconto'
                when t.tags like ('%aniversariantes_do_mes%') then 'aniversariantes_do_mes'
                when t.tags like ('%campanha_entrada_reduzida_pix%') then 'campanha_entrada_reduzida_pix'
                when t.tags like ('%resolva_sua_pendecia_v2%') then 'resolva_sua_pendecia_v2'
                when t.tags like ('%aviso_protesto_em_cartorio%') then 'aviso_protesto_em_cartorio'
                when t.tags like ('%campanha_entrada_reduzida%') then 'campanha_entrada_reduzida'
                when t.tags like ('%campanha_entrada_reduzida_v2%') then 'campanha_entrada_reduzida_v2'
            end as droz_template,
            case when droz_template is not null then true else false end as is_ticket_from_template,

            /* Tickets Metrics*/
            tm.business_requester_wait_time_in_minutes,
            tm.business_first_reply_time_in_minutes,
            tm.business_full_resolution_time_in_minutes,
            tm.business_first_resolution_time_in_minutes,
            tm.business_agent_wait_time_in_minutes,
            tm.business_on_hold_time_in_minutes,
            tm.calendar_requester_wait_time_in_minutes,
            tm.calendar_first_reply_time_in_minutes,
            tm.calendar_full_resolution_time_in_minutes,
            tm.calendar_first_resolution_time_in_minutes,
            tm.calendar_agent_wait_time_in_minutes,
            tm.calendar_on_hold_time_in_minutes,

            /* Ticket Satisfaction */
            case when ts.client_satisfied = true and ts.satisfaction_question_sent = true then true
                when ts.client_satisfied = false and ts.satisfaction_question_sent = true then false
                else null
            end as client_satisfied,
            case when ts.client_unsatisfied = true and ts.satisfaction_question_sent = true then true
                when ts.client_unsatisfied = false and ts.satisfaction_question_sent = true then false
                else null
            end as client_unsatisfied,
            case
                when ts.satisfaction_question_sent = true then true
                else false
            end as satisfaction_question_sent,

            /* Time between Cloudia and Analysts */
            cl.wait_time_between_claudia_and_analysts_in_minutes,

            /*Ticket Satisfaction Changes*/
            tsc.more_satisfied_with_claudia_than_analyst,
            tsc.more_satisfied_with_analyst_than_claudia,
            tsc.equally_satisfied_with_claudia_and_analyst

        from CAPIM_DATA.source_staging.source_zendesk_tickets as t
        left join CAPIM_DATA.source_staging.source_zendesk_ticket_metrics as tm
            on t.ticket_id = tm.ticket_id
        left join CAPIM_DATA.source_staging.source_zendesk_groups as gp
            on t.group_id = gp.group_id
        left join CAPIM_DATA.source_staging.source_zendesk_users as zu
            on t.assignee_id = zu.user_id
        left join CAPIM_DATA.source_staging.source_zendesk_users as uz
            on t.requester_id = uz.user_id
        left join CAPIM_DATA.source_staging.source_zendesk_organizations as og
            on t.organization_id = og.organization_id
        left join CAPIM_DATA.intermediate.int_def_zendesk_ticket_satisfaction as ts
            on t.ticket_id = ts.ticket_id
        left join CAPIM_DATA.intermediate.int_def_zendesk_time_claudia_and_analyst as cl
            on t.ticket_id = cl.ticket_id
        left join CAPIM_DATA.intermediate.int_def_zendesk_ticket_satisfaction_changes as tsc
            on t.ticket_id = tsc.ticket_id

    ),
    last_source_user_clinic as (

        select
            cast(sr.user_id as varchar) as user_id,
            sr.retail_id,
            row_number() over(partition by sr.user_id order by sr.request_created_at desc) as r_number
        from CAPIM_DATA.source_staging.source_requests as sr

    ),
    last_source_dash_user_clinic as (

        select
            sdu.user_email,
            sdu.clinic_id,
            row_number() over(partition by sdu.user_email order by sdu.user_created_at desc) as r_number
        from CAPIM_DATA.source_staging.source_dash_users as sdu

    ),
    ticket_owner_information as (
        select
            *
        from CAPIM_DATA.intermediate.int_def_zendesk_ticket_owner
    ),
    zendesk_tickets_raw as (

        select
            /* Primary Key */
            zr.zendesk_ticket_id,

            /* Timestamps */
            zr.ticket_created_at,
            zr.ticket_creation_date,
            zr.ticket_updated_at,
            zr.ticket_assigned_at,
            zr.latest_comment_added_at,
            zr.ticket_solved_at,

            /* Tickets Informations */
            cast(coalesce(zr.org_external_id,du.clinic_id,lu.retail_id) as int) as clinic_id,
            du.clinic_id as dash_clinic_id,
            lu.retail_id as lu_clinic_id,
            zr.end_user_id,
            zr.end_user_external_id,
            zr.agent_id,
            zr.agent_external_id,
            zr.agent_name,
            zr.group_id,
            zr.group_name,
            zr.is_public,
            zr.description,
            zr.default_group,
            zr.group_deleted,
            zr.organization_id,
            zr.org_external_id,
            zr.channel,
            zr.type,
            zr.reason,
            zr.subject,
            zr.priority,
            zr.status,
            zr.tags,
            zr.satisfaction_rating,
            zr.from_messaging_channel,
            zr.droz_template,
            zr.is_ticket_from_template,

            /* Time between Cloudia and Analysts */
            zr.wait_time_between_claudia_and_analysts_in_minutes,

            /* Tickets Metrics*/
            zr.business_requester_wait_time_in_minutes,
            zr.business_first_reply_time_in_minutes,
            zr.business_full_resolution_time_in_minutes,
            zr.business_first_resolution_time_in_minutes,
            zr.business_agent_wait_time_in_minutes,
            zr.business_on_hold_time_in_minutes,
            zr.calendar_requester_wait_time_in_minutes,
            zr.calendar_first_reply_time_in_minutes,
            zr.calendar_full_resolution_time_in_minutes,
            zr.calendar_first_resolution_time_in_minutes,
            zr.calendar_agent_wait_time_in_minutes,
            zr.calendar_on_hold_time_in_minutes,

            /* Ticket Owner Information */
            toi.ticket_owner_author_id,
            toi.ticket_owner_agent_name,
            toi.ticket_owner_time_on_ticket_in_minutes,
            toi.possible_owners_by_ticket,
            toi.first_comment_by_agent,
            toi.first_comment_by_a_owner_agent,
            toi.qty_of_agents_involved,
            toi.qty_of_comments_by_agents,
            toi.involved_agent_list,
            toi.involved_agent_author_id_list,

            /* Ticket Satisfaction */
            zr.client_satisfied,
            zr.client_unsatisfied,
            zr.satisfaction_question_sent,

            /*Ticket Satisfaction Changes*/
            zr.more_satisfied_with_claudia_than_analyst,
            zr.more_satisfied_with_analyst_than_claudia,
            zr.equally_satisfied_with_claudia_and_analyst

        from prep_zendesk_tickets_raw as zr
        left join last_source_dash_user_clinic as du
            on du.user_email = zr.end_user_external_id
            and du.r_number = 1
        left join last_source_user_clinic as lu
            on lu.user_id = zr.end_user_external_id
            and lu.r_number = 1
        left join ticket_owner_information as toi
            on toi.zendesk_ticket_id = zr.zendesk_ticket_id

    )

select *
from zendesk_tickets_raw