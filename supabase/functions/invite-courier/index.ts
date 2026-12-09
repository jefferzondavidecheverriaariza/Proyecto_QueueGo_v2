import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const supabaseUrl = Deno.env.get("SUPABASE_URL");
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

if (!supabaseUrl || !serviceRoleKey) {
  throw new Error("Supabase function secrets are not configured.");
}

const admin = createClient(supabaseUrl, serviceRoleKey, {
  auth: { autoRefreshToken: false, persistSession: false },
});

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (request.method !== "POST") {
    return jsonResponse(405, { error: "Método no permitido." });
  }

  const token = request.headers
    .get("Authorization")
    ?.match(/^Bearer\s+(.+)$/i)?.[1];

  if (!token) {
    return jsonResponse(401, { error: "Debes iniciar sesión como Central." });
  }

  const {
    data: { user },
    error: authError,
  } = await admin.auth.getUser(token);

  if (authError || !user) {
    return jsonResponse(401, { error: "La sesión no es válida." });
  }

  const { data: caller, error: profileError } = await admin
    .from("profiles")
    .select("role, active")
    .eq("id", user.id)
    .maybeSingle();

  if (profileError) {
    console.error("Could not verify central account.", profileError.message);
    return jsonResponse(500, { error: "No pudimos validar la cuenta de Central." });
  }

  if (caller?.role !== "central" || caller.active !== true) {
    return jsonResponse(403, { error: "Solo Central puede invitar repartidores." });
  }

  let input: unknown;
  try {
    input = await request.json();
  } catch {
    return jsonResponse(400, { error: "La solicitud no tiene un formato válido." });
  }

  if (typeof input !== "object" || input === null || Array.isArray(input)) {
    return jsonResponse(400, { error: "La solicitud no tiene un formato válido." });
  }

  const body = input as Record<string, unknown>;
  const value = (key: string) =>
    typeof body[key] === "string" ? body[key].trim() : "";

  const fullName = value("full_name");
  const documentType = value("document_type");
  const documentNumber = value("document_number");
  const phone = value("phone");
  const email = value("email").toLowerCase();
  const vehicleType = value("vehicle_type");
  const vehiclePlate = value("vehicle_plate").toUpperCase();

  if (
    fullName.length < 2 ||
    !["CC", "CE", "TI", "PA"].includes(documentType) ||
    !/^\d{5,12}$/.test(documentNumber) ||
    !/^\d{10}$/.test(phone) ||
    !/^[\w.+-]+@[\w-]+(\.[\w-]+)+$/.test(email) ||
    !["Moto", "Bicicleta", "Carro", "Otro"].includes(vehicleType) ||
    vehiclePlate.length < 3 ||
    vehiclePlate.length > 12
  ) {
    return jsonResponse(400, { error: "Revisa los datos del repartidor." });
  }

  const { data, error: inviteError } = await admin.auth.admin.inviteUserByEmail(
    email,
    {
      data: {
        role: "repartidor",
        full_name: fullName,
        document_type: documentType,
        document_number: documentNumber,
        phone,
        vehicle_type: vehicleType,
        vehicle_plate: vehiclePlate,
      },
      redirectTo: "queuego://login-callback",
    },
  );

  if (inviteError) {
    const alreadyExists = /already|registered|exists/i.test(inviteError.message);
    return jsonResponse(alreadyExists ? 409 : 400, {
      error: alreadyExists
        ? "Ya existe una cuenta con ese correo."
        : "No pudimos enviar la invitación. Verifica el correo e inténtalo de nuevo.",
    });
  }

  if (!data.user) {
    return jsonResponse(500, { error: "Supabase no devolvió la cuenta invitada." });
  }

  return jsonResponse(201, {
    user_id: data.user.id,
    email: data.user.email,
  });
});
