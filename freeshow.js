/**
 * Cliente REST para FreeShow.
 *
 * FreeShow debe estar ejecutándose en el mismo equipo/navegador que SoundTeam.
 * REST predeterminado: http://127.0.0.1:5506
 * WebSocket predeterminado: http://127.0.0.1:5505
 *
 * No guardar la contraseña de FreeShow en Supabase ni compartirla entre sedes.
 */

export const FREESHOW_DEFAULT_REST_URL = "http://127.0.0.1:5506";

export function createFreeShowClient({ baseUrl = FREESHOW_DEFAULT_REST_URL, authKey = "" } = {}) {
  const endpoint = String(baseUrl || FREESHOW_DEFAULT_REST_URL).trim().replace(/\/$/, "");

  async function command(action, data = {}) {
    if (!action) throw new Error("Acción de FreeShow no especificada.");

    const headers = { "Content-Type": "application/json" };
    if (authKey) headers.Authorization = `Bearer ${authKey}`;

    let response;
    try {
      response = await fetch(endpoint, {
        method: "POST",
        headers,
        body: JSON.stringify({ action, ...data }),
      });
    } catch (error) {
      throw new Error(
        "No se pudo conectar con FreeShow. Comprueba que esté abierto, que la API REST esté activada y que la dirección sea correcta."
      );
    }

    const raw = await response.text();
    let result = raw;
    try {
      result = raw ? JSON.parse(raw) : null;
    } catch (_) {}

    if (!response.ok) {
      if (response.status === 401) {
        throw new Error("FreeShow rechazó la contraseña de conexión.");
      }
      throw new Error(`FreeShow respondió con error HTTP ${response.status}.`);
    }

    return result;
  }

  return {
    command,
    getProjects: () => command("get_projects"),
    getShows: () => command("get_shows"),
    getOutput: () => command("get_output"),
    nextSlide: () => command("next_slide"),
    previousSlide: () => command("previous_slide"),
    selectProject: (id) => command("id_select_project", { id }),
    selectProjectItem: (index) => command("index_select_project_item", { index }),
    selectShow: (value) => command("name_select_show", { value }),
    selectSlide: (index, showId) =>
      command("index_select_slide", { index, ...(showId ? { showId } : {}) }),
    startShow: (id) => command("start_show", { id }),
    createShow: (text, name, category) =>
      command("create_show", { text, ...(name ? { name } : {}), ...(category ? { category } : {}) }),
  };
}
