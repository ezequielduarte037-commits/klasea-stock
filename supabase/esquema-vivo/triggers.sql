-- Triggers de producción, por tabla. Generado por tools/drift-base/esquema.mjs: no editar a mano.

-- bot_conversations
CREATE TRIGGER trg_bot_conversations_updated_at BEFORE UPDATE ON public.bot_conversations FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- calendario_eventos
CREATE TRIGGER notificaciones_logistica_encolar AFTER INSERT OR DELETE OR UPDATE ON public.calendario_eventos FOR EACH ROW EXECUTE FUNCTION notificaciones_logistica_encolar();
CREATE TRIGGER trg_calendario_eventos_auditar AFTER INSERT OR UPDATE ON public.calendario_eventos FOR EACH ROW EXECUTE FUNCTION calendario_eventos_auditar();
CREATE TRIGGER trg_calendario_eventos_touch BEFORE INSERT OR UPDATE ON public.calendario_eventos FOR EACH ROW EXECUTE FUNCTION calendario_eventos_touch();
CREATE TRIGGER z_notificaciones_logistica_marcar BEFORE INSERT OR UPDATE ON public.calendario_eventos FOR EACH ROW EXECUTE FUNCTION notificaciones_logistica_marcar();

-- clientes
CREATE TRIGGER clientes_updated_at BEFORE UPDATE ON public.clientes FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- compras_aviso_comentarios
CREATE TRIGGER trg_compras_aviso_comentarios_updated_at BEFORE UPDATE ON public.compras_aviso_comentarios FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- compras_avisos
CREATE TRIGGER notificaciones_aviso_encolar AFTER INSERT OR UPDATE OF prioridad ON public.compras_avisos FOR EACH ROW EXECUTE FUNCTION notificaciones_panol_avisos_encolar();
CREATE TRIGGER trg_compras_avisos_updated_at BEFORE UPDATE ON public.compras_avisos FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- compras_calendario_items
CREATE TRIGGER trg_compras_calendario_items_touch BEFORE INSERT OR UPDATE ON public.compras_calendario_items FOR EACH ROW EXECUTE FUNCTION compras_calendario_touch();

-- compras_calendario_rubros
CREATE TRIGGER trg_compras_calendario_rubros_touch BEFORE INSERT OR UPDATE ON public.compras_calendario_rubros FOR EACH ROW EXECUTE FUNCTION compras_calendario_touch();

-- compras_pizarra_columnas
CREATE TRIGGER trg_compras_pizarra_columnas_touch BEFORE INSERT OR UPDATE ON public.compras_pizarra_columnas FOR EACH ROW EXECUTE FUNCTION compras_calendario_touch();

-- compras_pizarra_estados
CREATE TRIGGER trg_compras_pizarra_estados_touch BEFORE INSERT OR UPDATE ON public.compras_pizarra_estados FOR EACH ROW EXECUTE FUNCTION compras_calendario_touch();

-- compras_pizarra_semanas
CREATE TRIGGER trg_compras_pizarra_semanas_touch BEFORE INSERT OR UPDATE ON public.compras_pizarra_semanas FOR EACH ROW EXECUTE FUNCTION compras_calendario_touch();

-- compras_plazos_proveedor
CREATE TRIGGER trg_compras_plazos_proveedor_touch BEFORE INSERT OR UPDATE ON public.compras_plazos_proveedor FOR EACH ROW EXECUTE FUNCTION compras_calendario_touch();

-- consumibles_config
CREATE TRIGGER trg_consumibles_config_audit AFTER INSERT OR UPDATE ON public.consumibles_config FOR EACH ROW EXECUTE FUNCTION consumibles_config_registrar_audit();
CREATE TRIGGER trg_consumibles_config_touch BEFORE INSERT OR UPDATE ON public.consumibles_config FOR EACH ROW EXECUTE FUNCTION consumibles_config_touch();

-- consumibles_movimientos
CREATE TRIGGER trg_consumibles_bloquear_pedido_al_recibir BEFORE INSERT OR UPDATE OF pedido_item_id ON public.consumibles_movimientos FOR EACH ROW WHEN ((new.pedido_item_id IS NOT NULL)) EXECUTE FUNCTION consumibles_bloquear_pedido_al_recibir();
CREATE TRIGGER trg_consumibles_exigir_firma BEFORE INSERT ON public.consumibles_movimientos FOR EACH ROW WHEN ((new.tipo = 'retiro'::text)) EXECUTE FUNCTION consumibles_exigir_firma();
CREATE TRIGGER trg_consumibles_movimiento_completar BEFORE INSERT ON public.consumibles_movimientos FOR EACH ROW EXECUTE FUNCTION consumibles_movimiento_completar();
CREATE TRIGGER trg_consumibles_movimiento_solo_anular BEFORE UPDATE ON public.consumibles_movimientos FOR EACH ROW EXECUTE FUNCTION consumibles_movimiento_solo_anular();
CREATE TRIGGER zz_consumibles_correccion_conservar BEFORE INSERT ON public.consumibles_movimientos FOR EACH ROW EXECUTE FUNCTION consumibles_correccion_conservar();

-- consumibles_pedido_items
CREATE TRIGGER trg_consumibles_pedido_items_solo_borrador BEFORE INSERT OR DELETE OR UPDATE ON public.consumibles_pedido_items FOR EACH ROW EXECUTE FUNCTION consumibles_pedido_items_solo_borrador();

-- consumibles_pedidos
CREATE TRIGGER trg_consumibles_pedidos_touch BEFORE UPDATE ON public.consumibles_pedidos FOR EACH ROW EXECUTE FUNCTION consumibles_pedidos_touch();

-- equipos
CREATE TRIGGER equipos_registrar_movimiento AFTER INSERT OR UPDATE ON public.equipos FOR EACH ROW EXECUTE FUNCTION equipos_registrar_movimiento();
CREATE TRIGGER equipos_reserva_coherente BEFORE INSERT OR UPDATE ON public.equipos FOR EACH ROW EXECUTE FUNCTION equipos_reserva_coherente();
CREATE TRIGGER equipos_sellar BEFORE INSERT OR UPDATE ON public.equipos FOR EACH ROW EXECUTE FUNCTION equipos_sellar();

-- laminacion_barcos
CREATE TRIGGER trg_laminacion_barcos_updated_at BEFORE UPDATE ON public.laminacion_barcos FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- laminacion_movimientos
CREATE TRIGGER trg_laminacion_movimiento_vincular_obra BEFORE INSERT OR UPDATE OF destino, obra, produccion_obra_id ON public.laminacion_movimientos FOR EACH ROW EXECUTE FUNCTION vincular_movimiento_laminacion_a_obra();

-- laminacion_pedidos
CREATE TRIGGER trg_laminacion_pedido_sync_pr AFTER INSERT OR UPDATE OF estado, cantidad_recibida ON public.laminacion_pedidos FOR EACH ROW EXECUTE FUNCTION sync_laminacion_pedido_to_pr();

-- laminacion_piezas
CREATE TRIGGER trg_laminacion_piezas_updated BEFORE UPDATE ON public.laminacion_piezas FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- linea_compra_etapa_materiales
CREATE TRIGGER trg_audit_linea_compra_etapa_materiales AFTER INSERT OR DELETE OR UPDATE ON public.linea_compra_etapa_materiales FOR EACH ROW EXECUTE FUNCTION compras_auditar();
CREATE TRIGGER trg_lcem_etapa_desde_tarea BEFORE INSERT OR UPDATE OF linea_proceso_tarea_id ON public.linea_compra_etapa_materiales FOR EACH ROW EXECUTE FUNCTION compras_material_etapa_desde_tarea();
CREATE TRIGGER trg_lcem_updated_at BEFORE UPDATE ON public.linea_compra_etapa_materiales FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- linea_compra_etapa_procesos
CREATE TRIGGER trg_linea_compra_enlace_sincronizar AFTER INSERT OR DELETE ON public.linea_compra_etapa_procesos FOR EACH ROW EXECUTE FUNCTION produccion_enlace_sincronizar_compras();

-- linea_compra_etapas
CREATE TRIGGER trg_audit_linea_compra_etapas AFTER INSERT OR DELETE OR UPDATE ON public.linea_compra_etapas FOR EACH ROW EXECUTE FUNCTION compras_auditar();
CREATE TRIGGER trg_linea_compra_etapas_updated_at BEFORE UPDATE ON public.linea_compra_etapas FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- linea_plantillas
CREATE TRIGGER trg_linea_plantillas_upd BEFORE UPDATE ON public.linea_plantillas FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- linea_proceso_materiales
CREATE TRIGGER trg_linea_proceso_materiales_updated_at BEFORE UPDATE ON public.linea_proceso_materiales FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_lpm_etapa_desde_tarea BEFORE INSERT OR UPDATE OF linea_proceso_id, linea_proceso_tarea_id ON public.linea_proceso_materiales FOR EACH ROW EXECUTE FUNCTION produccion_material_etapa_desde_tarea();
CREATE TRIGGER trg_produccion_material_auditar AFTER INSERT OR DELETE OR UPDATE ON public.linea_proceso_materiales FOR EACH ROW EXECUTE FUNCTION produccion_material_auditar();
CREATE TRIGGER trg_produccion_material_sincronizar_compras AFTER INSERT OR DELETE OR UPDATE ON public.linea_proceso_materiales FOR EACH ROW EXECUTE FUNCTION produccion_material_sincronizar_compras();

-- linea_proceso_tarea_archivos
CREATE TRIGGER trg_produccion_tarea_archivo_auditar AFTER INSERT OR DELETE OR UPDATE ON public.linea_proceso_tarea_archivos FOR EACH ROW EXECUTE FUNCTION produccion_tarea_archivo_auditar();

-- marmoleria_envios
CREATE TRIGGER trg_marmol_actualizado BEFORE UPDATE ON public.marmoleria_envios FOR EACH ROW EXECUTE FUNCTION set_actualizado_en();

-- movimientos
CREATE TRIGGER trg_maderas_movimiento_vincular_obra BEFORE INSERT OR UPDATE OF obra, produccion_obra_id ON public.movimientos FOR EACH ROW EXECUTE FUNCTION vincular_movimiento_madera_a_obra();

-- muebles_recepciones
CREATE TRIGGER trg_muebles_rec_actualizado BEFORE UPDATE ON public.muebles_recepciones FOR EACH ROW EXECUTE FUNCTION set_actualizado_en();

-- obra_compra_etapa_materiales
CREATE TRIGGER trg_audit_obra_compra_etapa_materiales AFTER INSERT OR DELETE OR UPDATE ON public.obra_compra_etapa_materiales FOR EACH ROW EXECUTE FUNCTION compras_auditar();
CREATE TRIGGER trg_ocem_etapa_desde_tarea BEFORE INSERT OR UPDATE OF linea_proceso_tarea_id ON public.obra_compra_etapa_materiales FOR EACH ROW EXECUTE FUNCTION compras_material_etapa_desde_tarea();
CREATE TRIGGER trg_ocem_updated_at BEFORE UPDATE ON public.obra_compra_etapa_materiales FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- obra_compra_etapa_procesos
CREATE TRIGGER trg_obra_compra_enlace_sincronizar AFTER INSERT OR DELETE ON public.obra_compra_etapa_procesos FOR EACH ROW EXECUTE FUNCTION produccion_enlace_sincronizar_compras();

-- obra_compra_etapas
CREATE TRIGGER trg_audit_obra_compra_etapas AFTER INSERT OR DELETE OR UPDATE ON public.obra_compra_etapas FOR EACH ROW EXECUTE FUNCTION compras_auditar();
CREATE TRIGGER trg_obra_compra_etapas_updated_at BEFORE UPDATE ON public.obra_compra_etapas FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- obra_memorias
CREATE TRIGGER trg_obra_memorias_quien_guardo BEFORE INSERT OR UPDATE ON public.obra_memorias FOR EACH ROW EXECUTE FUNCTION obra_memorias_quien_guardo();
CREATE TRIGGER trg_obra_memorias_registrar_cambios AFTER INSERT OR UPDATE ON public.obra_memorias FOR EACH ROW EXECUTE FUNCTION obra_memorias_registrar_cambios();
CREATE TRIGGER trg_obra_memorias_updated BEFORE UPDATE ON public.obra_memorias FOR EACH ROW EXECUTE FUNCTION update_obra_memorias_timestamp();

-- obra_timeline
CREATE TRIGGER trg_dias_reales BEFORE UPDATE ON public.obra_timeline FOR EACH ROW EXECUTE FUNCTION fn_calcular_dias_reales();
CREATE TRIGGER trg_gap_procesos AFTER UPDATE ON public.obra_timeline FOR EACH ROW EXECUTE FUNCTION fn_calcular_gap();

-- ordenes_compra
CREATE TRIGGER set_ordenes_compra_updated_at BEFORE UPDATE ON public.ordenes_compra FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- panol_devoluciones
CREATE TRIGGER trg_panol_devoluciones_touch BEFORE UPDATE ON public.panol_devoluciones FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- panol_envio_items
CREATE TRIGGER panol_copiar_propuesta_al_recibir AFTER INSERT OR UPDATE ON public.panol_envio_items FOR EACH ROW WHEN (((new.propuesta_ficha IS NOT NULL) AND (new.obra_snapshot_item_id IS NOT NULL))) EXECUTE FUNCTION panol_copiar_propuesta_al_recibir();
CREATE TRIGGER trg_aa_panol_fijar_sede_recepcion_fisica AFTER INSERT OR UPDATE OF estado, cantidad_recibida ON public.panol_envio_items FOR EACH ROW EXECUTE FUNCTION panol_fijar_sede_recepcion_fisica();
CREATE TRIGGER trg_log_panol_item AFTER UPDATE ON public.panol_envio_items FOR EACH ROW EXECUTE FUNCTION log_panol_item_evento();
CREATE TRIGGER trg_panol_envio_item_set_material_id BEFORE INSERT OR UPDATE OF obra_snapshot_item_id ON public.panol_envio_items FOR EACH ROW EXECUTE FUNCTION panol_envio_item_set_material_id();
CREATE TRIGGER trg_panol_envio_items_updated BEFORE UPDATE ON public.panol_envio_items FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_panol_separar_recepcion_otra_sede BEFORE INSERT OR UPDATE OF estado, cantidad_recibida, obra_snapshot_item_id, purchase_request_item_id ON public.panol_envio_items FOR EACH ROW EXECUTE FUNCTION panol_separar_recepcion_otra_sede();
CREATE TRIGGER trg_panol_vincular_stock_al_recibir BEFORE INSERT OR UPDATE OF estado, cantidad_recibida ON public.panol_envio_items FOR EACH ROW EXECUTE FUNCTION panol_vincular_stock_al_recibir();
CREATE TRIGGER trg_sync_obra_snapshot_from_panol_item AFTER INSERT OR UPDATE OF estado, cantidad_recibida, nota, obra_snapshot_item_id, purchase_request_item_id ON public.panol_envio_items FOR EACH ROW EXECUTE FUNCTION sync_obra_snapshot_from_panol_item();
CREATE TRIGGER trg_sync_pr_item AFTER UPDATE ON public.panol_envio_items FOR EACH ROW EXECUTE FUNCTION sync_pr_item_on_panol();

-- panol_envios
CREATE TRIGGER notificaciones_panol_encolar AFTER INSERT OR UPDATE OF estado ON public.panol_envios FOR EACH ROW EXECUTE FUNCTION notificaciones_panol_avisos_encolar();
CREATE TRIGGER trg_panol_envios_updated BEFORE UPDATE ON public.panol_envios FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- panol_faltantes_compras
CREATE TRIGGER trg_panol_faltante_audit AFTER INSERT OR UPDATE ON public.panol_faltantes_compras FOR EACH ROW EXECUTE FUNCTION panol_faltante_audit();
CREATE TRIGGER trg_panol_faltante_fill_actor BEFORE UPDATE ON public.panol_faltantes_compras FOR EACH ROW EXECUTE FUNCTION panol_faltante_fill_actor();

-- panol_material_candidatos
CREATE TRIGGER trg_panol_material_candidatos_updated BEFORE UPDATE ON public.panol_material_candidatos FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- panol_material_duplicate_decisions
CREATE TRIGGER trg_panol_material_duplicate_decisions_updated_at BEFORE UPDATE ON public.panol_material_duplicate_decisions FOR EACH ROW EXECUTE FUNCTION touch_panol_material_duplicate_decisions_updated_at();

-- panol_material_modelo
CREATE TRIGGER trg_panol_material_modelo_sync_obras AFTER INSERT OR UPDATE OF cantidad, modelo, material_id ON public.panol_material_modelo FOR EACH ROW EXECUTE FUNCTION trg_sincronizar_cantidad_matriz_en_obras();

-- panol_material_normalizaciones
CREATE TRIGGER trg_panol_material_normalizaciones_touch BEFORE UPDATE ON public.panol_material_normalizaciones FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- panol_materiales
CREATE TRIGGER panol_materiales_sellar_sin_precio BEFORE INSERT OR UPDATE OF sin_precio_motivo ON public.panol_materiales FOR EACH ROW EXECUTE FUNCTION panol_materiales_sellar_sin_precio();
CREATE TRIGGER panol_productos_resueltos_por_revision AFTER UPDATE OF revisado ON public.panol_materiales FOR EACH ROW EXECUTE FUNCTION panol_productos_resueltos_por_revision();
CREATE TRIGGER panol_productos_revision_guardar BEFORE UPDATE OF revisado ON public.panol_materiales FOR EACH ROW EXECUTE FUNCTION panol_productos_revision_guardar();
CREATE TRIGGER trg_panol_materiales_audit AFTER UPDATE ON public.panol_materiales FOR EACH ROW EXECUTE FUNCTION panol_audit_materiales_changes();
CREATE TRIGGER trg_panol_materiales_fill_created_by BEFORE INSERT ON public.panol_materiales FOR EACH ROW EXECUTE FUNCTION panol_materiales_fill_created_by();
CREATE TRIGGER trg_panol_materiales_panol_solo_consumibles BEFORE INSERT OR UPDATE OF es_consumible ON public.panol_materiales FOR EACH ROW EXECUTE FUNCTION panol_materiales_panol_solo_consumibles();
CREATE TRIGGER trg_panol_materiales_stock_minimo_audit AFTER UPDATE OF stock_minimo ON public.panol_materiales FOR EACH ROW EXECUTE FUNCTION panol_audit_stock_minimo_change();
CREATE TRIGGER trg_panol_proteger_producto_en_compras BEFORE DELETE ON public.panol_materiales FOR EACH ROW EXECUTE FUNCTION panol_proteger_producto_en_compras();

-- panol_obra_cierre_items
CREATE TRIGGER trg_panol_obra_cierre_items_touch BEFORE UPDATE ON public.panol_obra_cierre_items FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- panol_obra_cierres
CREATE TRIGGER trg_panol_obra_cierres_touch BEFORE UPDATE ON public.panol_obra_cierres FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- panol_obra_configuracion
CREATE TRIGGER trg_panol_obra_configuracion_upd BEFORE UPDATE ON public.panol_obra_configuracion FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- panol_obra_materiales_snapshot
CREATE TRIGGER panol_guardar_revision_propuesta BEFORE UPDATE OF material_id ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION panol_guardar_revision_propuesta();
CREATE TRIGGER panol_productos_resueltos_por_vinculo AFTER UPDATE ON public.panol_obra_materiales_snapshot REFERENCING OLD TABLE AS anteriores NEW TABLE AS nuevos FOR EACH STATEMENT EXECUTE FUNCTION panol_productos_resueltos_por_vinculo();
CREATE TRIGGER panol_reposicion_detectar AFTER INSERT OR UPDATE OF estado ON public.panol_obra_materiales_snapshot FOR EACH ROW WHEN (((new.estado = 'egresado'::text) AND (new.egreso_destino_obra_id IS NOT NULL))) EXECUTE FUNCTION panol_reposicion_detectar();
CREATE TRIGGER trg_aa_panol_candado_renglon BEFORE DELETE OR UPDATE ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION panol_candado_renglon();
CREATE TRIGGER trg_materiales_adicional_recepcion_parcial BEFORE INSERT OR UPDATE ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION materiales_adicional_recepcion_parcial();
CREATE TRIGGER trg_panol_aa_reconciliar_remito_adicional BEFORE INSERT OR UPDATE ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION panol_reconciliar_remito_con_adicional();
CREATE TRIGGER trg_panol_ab_recepcion_parcial_adicional BEFORE INSERT OR UPDATE ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION panol_corregir_recepcion_parcial_adicional();
CREATE TRIGGER trg_panol_conservar_recepcion_sede BEFORE UPDATE OF panol_envio_item_id, stock_sede, recepcion_estado, recepcion_cantidad_recibida ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION panol_conservar_recepcion_sede();
CREATE TRIGGER trg_panol_obra_snapshot_audit AFTER UPDATE ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION panol_audit_obra_snapshot_changes();
CREATE TRIGGER trg_panol_obra_snapshot_updated BEFORE UPDATE ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_panol_snapshot_aplicar_configuracion_linea BEFORE INSERT ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION panol_snapshot_aplicar_configuracion_linea();
CREATE TRIGGER trg_panol_snapshot_estado_requiere_recepcion BEFORE INSERT OR UPDATE OF estado, recepcion_estado, panol_envio_item_id ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION panol_guard_snapshot_estado_recepcion();
CREATE TRIGGER trg_panol_snapshot_fill_actor BEFORE INSERT OR UPDATE ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION panol_snapshot_fill_actor();
CREATE TRIGGER trg_panol_snapshot_set_requisito_default BEFORE INSERT ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION panol_snapshot_set_requisito_default();
CREATE TRIGGER trg_snapshot_sede_linea BEFORE INSERT ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION panol_snapshot_sede_por_linea();
CREATE TRIGGER trg_snapshot_set_tipo BEFORE INSERT ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION panol_snapshot_set_tipo();
CREATE TRIGGER trg_torneria_panol_recepcion AFTER INSERT OR DELETE OR UPDATE OF obra_id, material_id, cantidad, estado, recepcion_estado, recepcion_cantidad_recibida ON public.panol_obra_materiales_snapshot FOR EACH ROW EXECUTE FUNCTION torneria_panol_desde_snapshot();

-- panol_opciones
CREATE TRIGGER trg_panol_opciones_upd BEFORE UPDATE ON public.panol_opciones FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- panol_requisito_productos
CREATE TRIGGER trg_panol_requisito_productos_updated BEFORE UPDATE ON public.panol_requisito_productos FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- panol_solicitud_fotos
CREATE TRIGGER trg_panol_solicitud_fotos_updated_at BEFORE UPDATE ON public.panol_solicitud_fotos FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- panol_solicitud_items
CREATE TRIGGER trg_panol_solicitud_item_control_stock BEFORE INSERT OR UPDATE OF material_id, cantidad, estado ON public.panol_solicitud_items FOR EACH ROW EXECUTE FUNCTION panol_solicitud_item_control_stock();
CREATE TRIGGER trg_panol_solicitud_items_updated_at BEFORE UPDATE ON public.panol_solicitud_items FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_panol_solicitud_sync_faltante AFTER INSERT OR DELETE OR UPDATE OF material_id, descripcion, codigo, cantidad, unidad, estado ON public.panol_solicitud_items FOR EACH ROW EXECUTE FUNCTION panol_solicitud_sync_faltante();

-- panol_solicitudes
CREATE TRIGGER trg_consumibles_espejo_solicitud AFTER UPDATE OF retirado_at ON public.panol_solicitudes FOR EACH ROW EXECUTE FUNCTION consumibles_espejo_solicitud();
CREATE TRIGGER trg_panol_solicitud_proteger_entregado BEFORE UPDATE OF estado, retirado_at ON public.panol_solicitudes FOR EACH ROW EXECUTE FUNCTION panol_solicitud_proteger_estado_entregado();
CREATE TRIGGER trg_panol_solicitud_recalcular_por_sede AFTER UPDATE OF sede_origen ON public.panol_solicitudes FOR EACH ROW EXECUTE FUNCTION panol_solicitud_recalcular_por_sede();
CREATE TRIGGER trg_panol_solicitudes_updated_at BEFORE UPDATE ON public.panol_solicitudes FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- pedido_items
CREATE TRIGGER trg_pedido_item_sync_pr AFTER INSERT OR UPDATE OF nota_recepcion ON public.pedido_items FOR EACH ROW EXECUTE FUNCTION sync_pedido_item_to_pr();

-- pedidos
CREATE TRIGGER trg_set_recibido_timestamp BEFORE UPDATE ON public.pedidos FOR EACH ROW EXECUTE FUNCTION set_recibido_timestamp();

-- prod_linea_muebles
CREATE TRIGGER trg_prod_linea_muebles_set_nro BEFORE INSERT ON public.prod_linea_muebles FOR EACH ROW EXECUTE FUNCTION prod_linea_muebles_set_nro();

-- produccion_obras
CREATE TRIGGER trg_panol_obra_cierre_estado AFTER INSERT OR UPDATE OF estado ON public.produccion_obras FOR EACH ROW EXECUTE FUNCTION panol_obra_cierre_on_estado();

-- purchase_additional_boards
CREATE TRIGGER trg_purchase_additional_boards_updated_at BEFORE UPDATE ON public.purchase_additional_boards FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- purchase_additional_items
CREATE TRIGGER trg_purchase_additional_items_updated_at BEFORE UPDATE ON public.purchase_additional_items FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- purchase_cashbox_closures
CREATE TRIGGER trg_purchase_cashbox_closures_updated_at BEFORE UPDATE ON public.purchase_cashbox_closures FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- purchase_cashbox_entries
CREATE TRIGGER trg_purchase_cashbox_entries_updated_at BEFORE UPDATE ON public.purchase_cashbox_entries FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- purchase_request_items
CREATE TRIGGER notificaciones_item_encolar AFTER UPDATE OF status ON public.purchase_request_items FOR EACH ROW EXECUTE FUNCTION notificaciones_compras_encolar();
CREATE TRIGGER trg_panol_purchase_item_estado_requiere_recepcion BEFORE UPDATE OF status ON public.purchase_request_items FOR EACH ROW EXECUTE FUNCTION panol_guard_purchase_item_estado_recepcion();
CREATE TRIGGER trg_pri_quien_cambio_el_estado BEFORE INSERT OR UPDATE ON public.purchase_request_items FOR EACH ROW EXECUTE FUNCTION marcar_quien_cambio_el_estado();
CREATE TRIGGER trg_purchase_item_bloquear_costos BEFORE INSERT OR DELETE OR UPDATE ON public.purchase_request_items FOR EACH ROW EXECUTE FUNCTION purchase_item_bloquear_costos();
CREATE TRIGGER trg_purchase_item_recalcular_costos AFTER INSERT OR DELETE OR UPDATE OF actual_amount, status, request_id ON public.purchase_request_items FOR EACH ROW EXECUTE FUNCTION purchase_item_recalcular_costos();
CREATE TRIGGER trg_purchase_item_supplier_terms BEFORE INSERT OR UPDATE OF request_id, material_id, catalog_source ON public.purchase_request_items FOR EACH ROW EXECUTE FUNCTION panol_aplicar_terminos_proveedor_a_item();
CREATE TRIGGER trg_purchase_request_item_sync_torneria AFTER UPDATE OF status ON public.purchase_request_items FOR EACH ROW EXECUTE FUNCTION torneria_sincronizar_compra_desde_item();
CREATE TRIGGER trg_purchase_request_items_updated_at BEFORE UPDATE ON public.purchase_request_items FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_sync_obra_snapshot_from_purchase_item AFTER UPDATE OF status ON public.purchase_request_items FOR EACH ROW EXECUTE FUNCTION sync_obra_snapshot_from_purchase_item();

-- purchase_requests
CREATE TRIGGER notificaciones_compras_encolar AFTER INSERT OR UPDATE ON public.purchase_requests FOR EACH ROW EXECUTE FUNCTION notificaciones_compras_encolar();
CREATE TRIGGER trg_compras_email_pedido_cambio AFTER UPDATE OF status, priority ON public.purchase_requests FOR EACH ROW EXECUTE FUNCTION compras_email_encolar();
CREATE TRIGGER trg_compras_email_pedido_nuevo AFTER INSERT ON public.purchase_requests FOR EACH ROW EXECUTE FUNCTION compras_email_encolar();
CREATE TRIGGER trg_pr_quien_cambio_el_estado BEFORE INSERT OR UPDATE ON public.purchase_requests FOR EACH ROW EXECUTE FUNCTION marcar_quien_cambio_el_estado();
CREATE TRIGGER trg_purchase_request_arrastra_lineas AFTER UPDATE OF status ON public.purchase_requests FOR EACH ROW EXECUTE FUNCTION purchase_request_arrastra_lineas();
CREATE TRIGGER trg_purchase_request_revertir_snapshot_al_borrar BEFORE DELETE ON public.purchase_requests FOR EACH ROW EXECUTE FUNCTION revertir_snapshot_al_borrar_pedido_compra();
CREATE TRIGGER trg_purchase_request_supplier_terms AFTER UPDATE OF proveedor ON public.purchase_requests FOR EACH ROW EXECUTE FUNCTION panol_refrescar_terminos_al_cambiar_proveedor();
CREATE TRIGGER trg_purchase_request_sync_torneria AFTER UPDATE OF status ON public.purchase_requests FOR EACH ROW EXECUTE FUNCTION torneria_sincronizar_compra_desde_pedido();
CREATE TRIGGER trg_purchase_requests_updated_at BEFORE UPDATE ON public.purchase_requests FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER trg_purchase_requests_validar_precio_compra BEFORE INSERT OR UPDATE OF status, actual_amount, itemized_costs ON public.purchase_requests FOR EACH ROW EXECUTE FUNCTION purchase_requests_validar_precio_compra();

-- request_comment_mentions
CREATE TRIGGER notificaciones_mencion_encolar AFTER INSERT ON public.request_comment_mentions FOR EACH ROW EXECUTE FUNCTION notificaciones_compras_encolar();

-- request_comments
CREATE TRIGGER notificaciones_comentario_encolar AFTER INSERT ON public.request_comments FOR EACH ROW EXECUTE FUNCTION notificaciones_compras_encolar();
CREATE TRIGGER trg_compras_email_mensaje AFTER INSERT ON public.request_comments FOR EACH ROW EXECUTE FUNCTION compras_email_encolar();
CREATE TRIGGER trg_request_comments_sync_last AFTER INSERT OR DELETE ON public.request_comments FOR EACH ROW EXECUTE FUNCTION purchase_requests_sync_last_comment();
CREATE TRIGGER trg_request_comments_updated_at BEFORE UPDATE ON public.request_comments FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- rrhh_ausencias
CREATE TRIGGER rrhh_ausencias_set_updated_at BEFORE UPDATE ON public.rrhh_ausencias FOR EACH ROW EXECUTE FUNCTION rrhh_ausencias_set_updated_at();

-- rrhh_empleado_obras
CREATE TRIGGER trg_rrhh_empleado_obras_touch BEFORE UPDATE ON public.rrhh_empleado_obras FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- rrhh_empleados
CREATE TRIGGER trg_rrhh_empleado_controlar_alta BEFORE INSERT OR UPDATE ON public.rrhh_empleados FOR EACH ROW EXECUTE FUNCTION rrhh_empleado_controlar_alta();
CREATE TRIGGER trg_rrhh_empleado_controlar_externo BEFORE UPDATE OF externo ON public.rrhh_empleados FOR EACH ROW EXECUTE FUNCTION rrhh_empleado_controlar_externo();
CREATE TRIGGER trg_rrhh_empleados_fecha_baja BEFORE INSERT OR UPDATE OF activo ON public.rrhh_empleados FOR EACH ROW EXECUTE FUNCTION rrhh_empleados_registrar_fecha_baja();

-- sistema_tickets
CREATE TRIGGER sistema_tickets_auditar_trg BEFORE UPDATE ON public.sistema_tickets FOR EACH ROW EXECUTE FUNCTION sistema_tickets_auditar();

-- torneria_item_materiales
CREATE TRIGGER trg_torneria_material_principal AFTER INSERT OR DELETE OR UPDATE ON public.torneria_item_materiales FOR EACH ROW EXECUTE FUNCTION torneria_sincronizar_material_principal();
CREATE TRIGGER trg_torneria_panol_materiales AFTER INSERT OR DELETE OR UPDATE ON public.torneria_item_materiales FOR EACH ROW EXECUTE FUNCTION torneria_panol_desde_item();

-- torneria_items
CREATE TRIGGER trg_torneria_aplicar_no_lleva BEFORE UPDATE OF no_lleva ON public.torneria_items FOR EACH ROW EXECUTE FUNCTION torneria_aplicar_no_lleva();
CREATE TRIGGER trg_torneria_heredar_insumo BEFORE INSERT ON public.torneria_items FOR EACH ROW EXECUTE FUNCTION torneria_heredar_insumo_de_plantilla();
CREATE TRIGGER trg_torneria_item_metadata_plantilla BEFORE INSERT ON public.torneria_items FOR EACH ROW EXECUTE FUNCTION torneria_aplicar_metadata_item_plantilla();
CREATE TRIGGER trg_torneria_items_audit AFTER INSERT OR DELETE OR UPDATE ON public.torneria_items FOR EACH ROW EXECUTE FUNCTION torneria_auditar_cambio();
CREATE TRIGGER trg_torneria_items_estampar_compra BEFORE UPDATE ON public.torneria_items FOR EACH ROW EXECUTE FUNCTION torneria_items_estampar_compra();
CREATE TRIGGER trg_torneria_items_recalcular AFTER UPDATE OF activo ON public.torneria_items FOR EACH ROW EXECUTE FUNCTION torneria_recalcular_desde_item();
CREATE TRIGGER trg_torneria_items_touch BEFORE UPDATE ON public.torneria_items FOR EACH ROW EXECUTE FUNCTION torneria_touch_row();
CREATE TRIGGER trg_torneria_panol_item AFTER INSERT OR DELETE OR UPDATE OF material_id, cantidad, activo, no_lleva, es_resultado ON public.torneria_items FOR EACH ROW EXECUTE FUNCTION torneria_panol_desde_item();
CREATE TRIGGER trg_torneria_propagar_insumo AFTER UPDATE OF es_insumo ON public.torneria_items FOR EACH ROW EXECUTE FUNCTION torneria_propagar_insumo_a_plantilla();
CREATE TRIGGER trg_torneria_propagar_material AFTER UPDATE OF material_id ON public.torneria_items FOR EACH ROW EXECUTE FUNCTION torneria_propagar_material_a_plantilla();
CREATE TRIGGER trg_torneria_resultado_cantidad AFTER UPDATE OF cantidad ON public.torneria_items FOR EACH ROW EXECUTE FUNCTION torneria_sincronizar_cantidad_resultado();

-- torneria_movimiento_items
CREATE TRIGGER trg_torneria_movimiento_items_recalcular AFTER INSERT OR DELETE OR UPDATE ON public.torneria_movimiento_items FOR EACH ROW EXECUTE FUNCTION torneria_recalcular_desde_movimiento_item();
CREATE TRIGGER trg_torneria_salida_egresa_panol AFTER INSERT ON public.torneria_movimiento_items FOR EACH ROW EXECUTE FUNCTION torneria_salida_egresa_panol();
CREATE TRIGGER trg_torneria_salida_egresa_panol_anticipado AFTER INSERT ON public.torneria_movimiento_items FOR EACH ROW EXECUTE FUNCTION torneria_salida_egresa_panol_anticipado();

-- torneria_movimientos
CREATE TRIGGER trg_torneria_movimientos_recalcular AFTER DELETE OR UPDATE OF operacion_id, tipo ON public.torneria_movimientos FOR EACH ROW EXECUTE FUNCTION torneria_recalcular_desde_movimiento();
CREATE TRIGGER trg_torneria_movimientos_touch BEFORE UPDATE ON public.torneria_movimientos FOR EACH ROW EXECUTE FUNCTION torneria_touch_row();

-- torneria_operacion_items
CREATE TRIGGER trg_torneria_operacion_items_touch BEFORE UPDATE ON public.torneria_operacion_items FOR EACH ROW EXECUTE FUNCTION torneria_touch_row();

-- torneria_operaciones
CREATE TRIGGER trg_torneria_operacion_metadata_plantilla BEFORE INSERT ON public.torneria_operaciones FOR EACH ROW EXECUTE FUNCTION torneria_aplicar_metadata_operacion_plantilla();
CREATE TRIGGER trg_torneria_operaciones_audit AFTER INSERT OR DELETE OR UPDATE ON public.torneria_operaciones FOR EACH ROW EXECUTE FUNCTION torneria_auditar_cambio();
CREATE TRIGGER trg_torneria_operaciones_touch BEFORE UPDATE ON public.torneria_operaciones FOR EACH ROW EXECUTE FUNCTION torneria_touch_row();

-- torneria_plantilla_item_materiales
CREATE TRIGGER trg_torneria_material_principal_plantilla AFTER INSERT OR DELETE OR UPDATE ON public.torneria_plantilla_item_materiales FOR EACH ROW EXECUTE FUNCTION torneria_sincronizar_material_principal_plantilla();

-- torneria_plantilla_items
CREATE TRIGGER trg_torneria_plantilla_items_touch BEFORE UPDATE ON public.torneria_plantilla_items FOR EACH ROW EXECUTE FUNCTION torneria_touch_row();

-- torneria_plantilla_operaciones
CREATE TRIGGER trg_torneria_plantilla_operaciones_touch BEFORE UPDATE ON public.torneria_plantilla_operaciones FOR EACH ROW EXECUTE FUNCTION torneria_touch_row();

-- torneria_plantillas
CREATE TRIGGER trg_torneria_plantillas_touch BEFORE UPDATE ON public.torneria_plantillas FOR EACH ROW EXECUTE FUNCTION torneria_touch_row();

-- torneria_procesos
CREATE TRIGGER trg_torneria_panol_proceso AFTER UPDATE OF estado ON public.torneria_procesos FOR EACH ROW EXECUTE FUNCTION torneria_panol_desde_proceso();
CREATE TRIGGER trg_torneria_procesos_audit AFTER UPDATE ON public.torneria_procesos FOR EACH ROW EXECUTE FUNCTION torneria_auditar_cambio();
CREATE TRIGGER trg_torneria_procesos_touch BEFORE UPDATE ON public.torneria_procesos FOR EACH ROW EXECUTE FUNCTION torneria_touch_row();

-- user_phones
CREATE TRIGGER trg_user_phones_updated_at BEFORE UPDATE ON public.user_phones FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- Además, trg_bloquear_escritura_cuenta_demo en 209 tablas (cuentas demo de sólo lectura).
