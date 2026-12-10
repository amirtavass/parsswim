const LOCAL_HOSTS = new Set(["localhost", "127.0.0.1"]);

function configuredOrigin() {
  const configured = process.env.NEXT_PUBLIC_API_URL;
  return configured ? configured.replace(/\/api\/?$/, "") : "";
}

// Same-origin in production: Next rewrites /api and /uploads to Express.
export function getApiOrigin() {
  if (typeof window !== "undefined") {
    if (LOCAL_HOSTS.has(window.location.hostname)) {
      return configuredOrigin() || "http://localhost:4000";
    }
    return "";
  }
  return configuredOrigin() || "http://127.0.0.1:4000";
}

export function getApiBaseUrl() {
  const origin = getApiOrigin();
  return origin ? `${origin}/api` : "/api";
}
