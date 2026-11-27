type VdoCipherVideo = {
  id: string;
  title: string;
  status: string;
  length: number | null;
};

type VideoListResponse = {
  count: number;
  rows: VdoCipherVideo[];
};

export type VdoCipherUploadCredentials = {
  videoId: string;
  clientPayload: {
    policy: string;
    key: string;
    "x-amz-signature": string;
    "x-amz-algorithm": string;
    "x-amz-date": string;
    "x-amz-credential": string;
    uploadLink: string;
  };
};

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null;
}

function getApiSecret() {
  const secret = process.env["VDOCIPHER_API_SECRET"]?.trim();
  if (!secret) {
    throw new Error("Falta configurar VDOCIPHER_API_SECRET en las variables del servidor.");
  }
  return secret;
}

function getAllowedDomains() {
  const domains = process.env["VDOCIPHER_ALLOWED_DOMAIN"]
    ?.split(",")
    .map((domain) => domain.trim())
    .filter(Boolean);

  if (
    !domains?.length ||
    domains.some((domain) => domain.includes("://") || domain.includes("/") || domain.includes("*"))
  ) {
    throw new Error(
      "Configura VDOCIPHER_ALLOWED_DOMAIN con tu dominio, sin protocolo ni rutas. Para pruebas puedes agregar localhost.",
    );
  }

  return domains.join(",");
}

function apiHeaders(secret: string) {
  return {
    Accept: "application/json",
    Authorization: `Apisecret ${secret}`,
    "Content-Type": "application/json",
  };
}

export async function listVdoCipherVideos({
  page,
  query,
}: {
  page: number;
  query: string;
}): Promise<VideoListResponse> {
  const url = new URL("https://dev.vdocipher.com/api/videos");
  url.searchParams.set("page", String(page));
  url.searchParams.set("limit", "40");
  if (query) url.searchParams.set("q", query);

  const response = await fetch(url, {
    headers: apiHeaders(getApiSecret()),
  });
  if (!response.ok) {
    throw new Error(`VdoCipher no pudo cargar la biblioteca de videos (HTTP ${response.status}).`);
  }

  const payload: unknown = await response.json();
  if (!isRecord(payload) || typeof payload.count !== "number" || !Array.isArray(payload.rows)) {
    throw new Error("VdoCipher devolvió una respuesta de biblioteca inválida.");
  }

  const rows = payload.rows.map((row): VdoCipherVideo => {
    if (
      !isRecord(row) ||
      typeof row.id !== "string" ||
      typeof row.title !== "string" ||
      typeof row.status !== "string"
    ) {
      throw new Error("VdoCipher devolvió un video con datos inválidos.");
    }

    return {
      id: row.id,
      title: row.title,
      status: row.status,
      length: typeof row.length === "number" ? row.length : null,
    };
  });

  return { count: payload.count, rows };
}

export async function createVdoCipherUploadCredentials({
  title,
}: {
  title: string;
}): Promise<VdoCipherUploadCredentials> {
  const url = new URL("https://dev.vdocipher.com/api/videos");
  url.searchParams.set("title", title);

  const response = await fetch(url, {
    method: "PUT",
    headers: apiHeaders(getApiSecret()),
  });
  if (!response.ok) {
    throw new Error(`VdoCipher no pudo iniciar la carga del video (HTTP ${response.status}).`);
  }

  const payload: unknown = await response.json();
  if (
    !isRecord(payload) ||
    typeof payload.videoId !== "string" ||
    !isRecord(payload.clientPayload)
  ) {
    throw new Error("VdoCipher devolvió credenciales de carga inválidas.");
  }

  const clientPayload = payload.clientPayload;
  if (
    typeof clientPayload.policy !== "string" ||
    typeof clientPayload.key !== "string" ||
    typeof clientPayload["x-amz-signature"] !== "string" ||
    typeof clientPayload["x-amz-algorithm"] !== "string" ||
    typeof clientPayload["x-amz-date"] !== "string" ||
    typeof clientPayload["x-amz-credential"] !== "string" ||
    typeof clientPayload.uploadLink !== "string"
  ) {
    throw new Error("VdoCipher devolvió credenciales de carga incompletas.");
  }
  const uploadUrl = new URL(clientPayload.uploadLink);
  if (uploadUrl.protocol !== "https:") {
    throw new Error("VdoCipher devolvió una URL de carga no segura.");
  }

  return {
    videoId: payload.videoId,
    clientPayload: {
      policy: clientPayload.policy,
      key: clientPayload.key,
      "x-amz-signature": clientPayload["x-amz-signature"],
      "x-amz-algorithm": clientPayload["x-amz-algorithm"],
      "x-amz-date": clientPayload["x-amz-date"],
      "x-amz-credential": clientPayload["x-amz-credential"],
      uploadLink: clientPayload.uploadLink,
    },
  };
}

export async function createVdoCipherPlayback({
  videoId,
}: {
  videoId: string;
}): Promise<{ otp: string; playbackInfo: string }> {
  const response = await fetch(
    `https://dev.vdocipher.com/api/videos/${encodeURIComponent(videoId)}/otp`,
    {
      method: "POST",
      headers: apiHeaders(getApiSecret()),
      body: JSON.stringify({
        ttl: 300,
        whitelisthref: getAllowedDomains(),
      }),
    },
  );
  if (!response.ok) {
    throw new Error(`VdoCipher no pudo autorizar la reproducción (HTTP ${response.status}).`);
  }

  const payload: unknown = await response.json();
  if (
    !isRecord(payload) ||
    typeof payload.otp !== "string" ||
    typeof payload.playbackInfo !== "string"
  ) {
    throw new Error("VdoCipher devolvió una autorización de reproducción inválida.");
  }

  return { otp: payload.otp, playbackInfo: payload.playbackInfo };
}
