import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";
import { respuestaFechaPayload } from "./solicitudLogistica.js";
import { puedeSolicitar } from "./waLogistica.ts";

export function botonesPropuesta(row: {id: string; propuesta_at: string}) {
  return [["aceptar", "Aceptar fecha"], ["rechazar", "Rechazar fecha"]].map(([accion, title]) => ({
    type: "reply", reply: { id: ["logistica", accion, row.id, row.propuesta_at].join("|"), title },
  }));
}

export function leerDecision(value: unknown) {
  const match = typeof value === "string" && /^logistica\|(aceptar|rechazar)\|([\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12})\|(\d{4}-\d\d-\d\dT[\d:.+-]+Z?)$/i.exec(value);
  if (!match || !Number.isFinite(Date.parse(match[3]))) return null;
  return { aceptar: match[1] === "aceptar", id: match[2], propuestaAt: match[3] };
}

export async function responderPropuesta(db: SupabaseClient, profile: {id: string;role?: string;is_admin?: boolean},
  decision: NonNullable<ReturnType<typeof leerDecision>>) {
  const vencida = "Esa propuesta ya cambió o fue respondida. Podés ver el estado actual en el calendario.";
  if (!puedeSolicitar(profile)) return "Tu perfil no tiene permiso para responder propuestas de Logística.";
  const vigente = (query: any) => query.eq("id", decision.id).eq("clase", "solicitud_logistica")
    .eq("created_by", profile.id).eq("estado", "fecha_propuesta").eq("propuesta_at", decision.propuestaAt);
  const { data: row, error } = await vigente(db.from("calendario_eventos")
    .select("fecha_propuesta,hora_propuesta,fecha_solicitada,hora_solicitada")).maybeSingle();
  if (error) throw error;
  if (!row) return vencida;
  const payload = respuestaFechaPayload(row, decision.aceptar, profile.id);
  const result = await vigente(db.from("calendario_eventos").update(payload)).select("id").maybeSingle();
  if (result.error) throw result.error;
  if (!result.data) return vencida;
  return decision.aceptar ? "Aceptaste la nueva fecha. Queda pendiente la confirmación final de Compras."
    : "Rechazaste la fecha. El movimiento volvió a Solicitado para que Compras lo coordine.";
}
