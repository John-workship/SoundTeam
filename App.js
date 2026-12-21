import React, { useState, useEffect, useRef } from "react";
import {
  StyleSheet,
  Text,
  View,
  TextInput,
  TouchableOpacity,
  ScrollView,
  Modal,
  Platform,
  Linking,
  Image,
  useWindowDimensions,
} from "react-native";
import { supabase, isSupabaseConfigured } from "./supabase";
import * as ImagePicker from "expo-image-picker";


const PALABRAS_CONECTORAS_TITULO = new Set([
  "y", "e", "o", "u", "de", "del", "la", "las", "el", "los",
  "en", "a", "al", "con", "por", "para", "sin", "sobre", "entre"
]);

const normalizarTituloCancion = (valor) => {
  const palabras = String(valor || "").replace(/\s+/g, " ").trim().split(" ").filter(Boolean);
  return palabras.map((palabra, indice) => {
    const minuscula = palabra.toLocaleLowerCase("es-CO");
    const clave = minuscula.replace(/^[¿¡"'([{]+|[.,;:!?)}\]"']+$/g, "");
    if (indice > 0 && PALABRAS_CONECTORAS_TITULO.has(clave)) return minuscula;
    return minuscula.replace(/^([¿¡"'([{]*)([a-záéíóúüñ])/u, (_, prefijo, letra) => prefijo + letra.toLocaleUpperCase("es-CO"));
  }).join(" ");
};

const obtenerClaveTituloCancion = (valor) =>
  normalizarTituloCancion(valor).normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();

const TEMAS = {
  azul: {
    bg: "#070B19",
    cardBg: "#101A32",
    border: "#2A3C66",
    primary: "#8B7CFF",
    textMain: "#F5F7FF",
    textSub: "#A7B5D8",
    banner: "#30266D",
    selectedDay: "#328BFF",
    nombre: "🌌 Futurista",
  },
  claro: {
    bg: "#F1F5F9",
    cardBg: "#FFFFFF",
    border: "#CBD5E1",
    primary: "#2563EB",
    textMain: "#0F172A",
    textSub: "#64748B",
    banner: "#7C3AED",
    selectedDay: "#EA580C",
    nombre: "☀️ Claro",
  },
  oscuro: {
    bg: "#000000",
    cardBg: "#121212",
    border: "#27272A",
    primary: "#6366F1",
    textMain: "#FAFAFA",
    textSub: "#A1A1AA",
    banner: "#4F46E5",
    selectedDay: "#8B5CF6",
    nombre: "🌙 Oscuro",
  },
  rosado: {
    bg: "#1F121A",
    cardBg: "#2D1B26",
    border: "#582B46",
    primary: "#EC4899",
    textMain: "#FFFFFF",
    textSub: "#F472B6",
    banner: "#DB2777",
    selectedDay: "#DB2777",
    nombre: "🌸 Rosado",
  },
  morado: {
    bg: "#141124",
    cardBg: "#1F1A3A",
    border: "#3E356D",
    primary: "#8B5CF6",
    textMain: "#FFFFFF",
    textSub: "#C4B5FD",
    banner: "#7C3AED",
    selectedDay: "#7C3AED",
    nombre: "🟣 Morado",
  },
  esmeralda: {
    bg: "#061A14",
    cardBg: "#0B2E25",
    border: "#134E3F",
    primary: "#10B981",
    textMain: "#FFFFFF",
    textSub: "#6EE7B7",
    banner: "#047857",
    selectedDay: "#059669",
    nombre: "🟢 Esmeralda",
  },
  sunset: {
    bg: "#1A0F0A",
    cardBg: "#2D1911",
    border: "#522C1E",
    primary: "#F97316",
    textMain: "#FFFFFF",
    textSub: "#FDBA74",
    banner: "#C2410C",
    selectedDay: "#EA580C",
    nombre: "🌅 Sunset",
  },
  minimal: {
    bg: "#121212",
    cardBg: "#1E1E1E",
    border: "#333333",
    primary: "#A3A3A3",
    textMain: "#E5E5E5",
    textSub: "#737373",
    banner: "#525252",
    selectedDay: "#737373",
    nombre: "⬛ Minimal",
  },
};


const SEDES_DISPONIBLES = [
  { id: "general", nombre: "Sede General" },
  { id: "norte", nombre: "Sede Norte" },
  { id: "sur", nombre: "Sede Sur" },
  { id: "occidente", nombre: "Sede Occidente" },
];


const CANCIONES_CONGREGACIONALES_INICIALES = [
  { titulo: "Santo, Santo, Santo", artista: "Reginald Heber / John B. Dykes", tono: "D", bpm: "92", compas: "4/4", tipo_set: "lenta" },
  { titulo: "Cuán grande es Él", artista: "Carl Boberg / Stuart K. Hine", tono: "G", bpm: "76", compas: "4/4", tipo_set: "lenta" },
  { titulo: "Sublime gracia", artista: "John Newton", tono: "G", bpm: "74", compas: "3/4", tipo_set: "lenta" },
  { titulo: "Grande es tu fidelidad", artista: "Thomas O. Chisholm / William M. Runyan", tono: "D", bpm: "78", compas: "3/4", tipo_set: "lenta" },
  { titulo: "A Dios sea la gloria", artista: "Andraé Crouch", tono: "G", bpm: "112", compas: "4/4", tipo_set: "rapida" },
  { titulo: "Hay poder en Jesús", artista: "Lewis E. Jones", tono: "G", bpm: "118", compas: "4/4", tipo_set: "rapida" },
  { titulo: "Oh qué amigo nos es Cristo", artista: "Joseph M. Scriven / Charles C. Converse", tono: "C", bpm: "84", compas: "4/4", tipo_set: "lenta" },
  { titulo: "En el monte Calvario", artista: "George Bennard", tono: "G", bpm: "78", compas: "4/4", tipo_set: "lenta" },
  { titulo: "Tal como soy", artista: "Charlotte Elliott / William B. Bradbury", tono: "D", bpm: "72", compas: "4/4", tipo_set: "lenta" },
  { titulo: "Castillo fuerte es nuestro Dios", artista: "Martín Lutero", tono: "C", bpm: "108", compas: "4/4", tipo_set: "rapida" },
  { titulo: "Firmes y adelante", artista: "Sabine Baring-Gould / Arthur S. Sullivan", tono: "G", bpm: "116", compas: "4/4", tipo_set: "rapida" },
  { titulo: "Cuando allá se pase lista", artista: "James M. Black", tono: "G", bpm: "104", compas: "4/4", tipo_set: "rapida" },
  { titulo: "Más cerca, oh Dios, de ti", artista: "Sarah F. Adams / Lowell Mason", tono: "C", bpm: "72", compas: "4/4", tipo_set: "lenta" },
  { titulo: "Roca de la eternidad", artista: "Augustus M. Toplady / Thomas Hastings", tono: "D", bpm: "76", compas: "4/4", tipo_set: "lenta" },
  { titulo: "La roca firme", artista: "Edward Mote / William B. Bradbury", tono: "G", bpm: "88", compas: "4/4", tipo_set: "lenta" },
  { titulo: "Victoria en Jesús", artista: "E. M. Bartlett", tono: "G", bpm: "116", compas: "4/4", tipo_set: "rapida" },
  { titulo: "Yo tengo un amigo que me ama", artista: "Coro congregacional tradicional", tono: "C", bpm: "112", compas: "4/4", tipo_set: "rapida" },
  { titulo: "Cristo no está muerto", artista: "Coro congregacional tradicional", tono: "G", bpm: "124", compas: "4/4", tipo_set: "rapida" },
  { titulo: "Jehová es mi guerrero", artista: "Coro congregacional tradicional", tono: "Em", bpm: "126", compas: "4/4", tipo_set: "rapida" },
  { titulo: "Yo celebraré", artista: "Coro congregacional tradicional", tono: "G", bpm: "120", compas: "4/4", tipo_set: "rapida" },
  { titulo: "Este es el día", artista: "Salmo 118:24 / coro congregacional", tono: "D", bpm: "116", compas: "4/4", tipo_set: "rapida" },
  { titulo: "Mi pensamiento eres tú, Señor", artista: "Coro congregacional tradicional", tono: "C", bpm: "88", compas: "4/4", tipo_set: "lenta" },
  { titulo: "Te alabaré, mi buen Jesús", artista: "Danilo Montero", tono: "G", bpm: "82", compas: "4/4", tipo_set: "lenta" },
  { titulo: "Tu fidelidad", artista: "Marcos Witt", tono: "D", bpm: "74", compas: "4/4", tipo_set: "lenta" },
  { titulo: "Abre mis ojos, oh Cristo", artista: "Paul Baloche", tono: "E", bpm: "76", compas: "4/4", tipo_set: "lenta" },
  { titulo: "Eres todopoderoso", artista: "Danilo Montero", tono: "A", bpm: "118", compas: "4/4", tipo_set: "rapida" },
  { titulo: "Quiero levantar mis manos", artista: "Danny Berrios", tono: "G", bpm: "78", compas: "4/4", tipo_set: "lenta" },
  { titulo: "El poder de tu amor", artista: "Geoff Bullock", tono: "G", bpm: "72", compas: "4/4", tipo_set: "lenta" },
  { titulo: "Renuévame", artista: "Marcos Witt", tono: "D", bpm: "76", compas: "4/4", tipo_set: "lenta" },
  { titulo: "Alabaré", artista: "Coro congregacional tradicional", tono: "G", bpm: "120", compas: "4/4", tipo_set: "rapida" },
]; 

const NOTAS_CROMATICAS = [
  "C", "C#", "D", "D#", "E", "F",
  "F#", "G", "G#", "A", "A#", "B"
];

const normalizarTonalidad = (valor) => {
  const texto = String(valor ?? "").trim();
  if (!texto) return "";
  const coincidencia = texto.match(/^([A-Ga-g])([#b]?)(.*)$/);
  return coincidencia
    ? `${coincidencia[1].toUpperCase()}${coincidencia[2]}${coincidencia[3].trim()}`
    : texto;
};

const obtenerTonalidadesRepertorio = (canciones = []) => {
  const tonos = [...new Set(canciones
    .map(c => normalizarTonalidad(c.tono))
    .filter(Boolean))];

  return tonos.sort((a, b) => {
    const indiceA = NOTAS_CROMATICAS.indexOf(a);
    const indiceB = NOTAS_CROMATICAS.indexOf(b);
    if (indiceA !== -1 && indiceB !== -1) return indiceA - indiceB;
    if (indiceA !== -1) return -1;
    if (indiceB !== -1) return 1;
    return a.localeCompare(b, "es");
  });
};

const obtenerNota = (nota, semitonos = 0) => {
  const equivalencias = { Db: 1, Eb: 3, Gb: 6, Ab: 8, Bb: 10 };
  const indice = equivalencias[nota] !== undefined
    ? equivalencias[nota]
    : NOTAS_CROMATICAS.indexOf(nota);

  if (indice < 0) return nota;
  return NOTAS_CROMATICAS[(indice + semitonos + 120) % 12];
};

const transponerAcorde = (acorde, semitonos) => {
  return acorde.split("/").map(parte => {
    const coincidencia = parte.match(/^([A-G](?:#|b)?)(.*)$/);
    if (!coincidencia) return parte;
    return obtenerNota(coincidencia[1], semitonos) + coincidencia[2];
  }).join("/");
};

const esEtiquetaSeccionLetra = (texto) =>
  /^(INTRO(?:DUCCIÓN)?|V\s*\d+|ESTROFA(?:\s*\d+)?|VERSO(?:\s*\d+)?|CORO(?:\s*\d+)?|ECO|ESTRIBILLO|PRE[\s-]?CORO|POST[\s-]?CORO|PUENTE(?:\s*\d+)?|INTERLUDIO|INSTRUMENTAL|FINAL|OUTRO|CODA|VUELTA|VAMP|BREAKDOWN|TAG)$/i.test(String(texto || "").trim());

const transponerLetra = (letra, semitonos) => {
  if (!letra || semitonos === 0) return letra || "";
  return letra.replace(/\[([^\]]+)\]/g, (completo, acorde) =>
    esEtiquetaSeccionLetra(acorde) ? completo : `[${transponerAcorde(acorde, semitonos)}]`
  );
};

const transponerTono = (tono, semitonos) => {
  const coincidencia = (tono || "C").match(/^([A-G](?:#|b)?)(.*)$/);
  if (!coincidencia) return tono || "C";
  return obtenerNota(coincidencia[1], semitonos) + coincidencia[2];
};

const obtenerIndiceCromatico = (tono) => {
  const coincidencia = String(tono || "C").match(/^([A-G](?:#|b)?)/);
  if (!coincidencia) return -1;
  return NOTAS_CROMATICAS.indexOf(obtenerNota(coincidencia[1], 0));
};

const calcularSemitonosEntreTonos = (tonoOrigen, tonoDestino) => {
  const origen = obtenerIndiceCromatico(tonoOrigen);
  const destino = obtenerIndiceCromatico(tonoDestino);
  if (origen < 0 || destino < 0) return 0;
  return (destino - origen + 12) % 12;
};

const convertirANashville = (letra, tono) => {
  if (!letra) return "";

  const notas = {
    C: 0, "C#": 1, Db: 1, D: 2, "D#": 3, Eb: 3,
    E: 4, F: 5, "F#": 6, Gb: 6, G: 7,
    "G#": 8, Ab: 8, A: 9, "A#": 10, Bb: 10, B: 11
  };

  const grados = ["1", "b2", "2", "b3", "3", "4",
    "b5", "5", "b6", "6", "b7", "7"];

  const coincidencia = (tono || "C").match(/^([A-G](?:#|b)?)/);
  const base = coincidencia && notas[coincidencia[1]] !== undefined
    ? notas[coincidencia[1]] : 0;

  const convertirAcorde = acorde => acorde.split("/").map(parte => {
    const match = parte.match(/^([A-G](?:#|b)?)(.*)$/);
    if (!match || notas[match[1]] === undefined) return parte;
    const intervalo = (notas[match[1]] - base + 12) % 12;
    return grados[intervalo] + match[2];
  }).join("/");

  return letra.replace(/\[([^\]]+)\]/g, (completo, acorde) =>
    esEtiquetaSeccionLetra(acorde) ? completo : `[${convertirAcorde(acorde)}]`
  );
};

export default function App() {
  const parametrosProyeccion = Platform.OS === "web" && typeof window !== "undefined"
    ? new URLSearchParams(window.location.search)
    : null;
  const idProyeccionURL = parametrosProyeccion?.get("soundTeamProjection") || null;
  const modoPantallaProyeccion = parametrosProyeccion?.get("soundTeamProjectionMode") === "letras_acordes"
    ? "letras_acordes"
    : "letras";
  const esModoProyeccion = !!idProyeccionURL;
  const [datosProyeccion, setDatosProyeccion] = useState(null);
  const [proyeccionEnPantallaCompleta, setProyeccionEnPantallaCompleta] = useState(false);
  const [mostrarGuiaVocal, setMostrarGuiaVocal] = useState(false);
  const [mostrarSeccionesProyeccion, setMostrarSeccionesProyeccion] = useState(true);
  const googleLoginEnCursoRef = useRef(false);
  const { width: anchoVentana } = useWindowDimensions();
  const esEscritorio = anchoVentana >= 1024;
  const esTablet = anchoVentana >= 600 && anchoVentana < 1024;
  const esMovil = anchoVentana < 600;
  const [semitonos, setSemitonos] = useState(0);
  const [modoNashville, setModoNashville] = useState(false);
  const [sedeIdSeleccionada, setSedeIdSeleccionada] = useState("general");
  const [integrantes, setIntegrantes] = useState([]);
  const [filtroEstadoIntegrantes, setFiltroEstadoIntegrantes] = useState("activo");
  const [vistaEquipo, setVistaEquipo] = useState("miembros");
  const [auditoriaItems, setAuditoriaItems] = useState([]);
  const [cargandoAuditoria, setCargandoAuditoria] = useState(false);
  const [errorAuditoria, setErrorAuditoria] = useState("");
  const [filtroAuditoriaSede, setFiltroAuditoriaSede] = useState("");
  const [busquedaAuditoria, setBusquedaAuditoria] = useState("");
  const [filtroAuditoriaTipo, setFiltroAuditoriaTipo] = useState("todos");
  const [perfilesDisponibles, setPerfilesDisponibles] = useState([]);
  const [sesionAuthSinPerfil, setSesionAuthSinPerfil] = useState(false);
  const [tokenInvitacionInput, setTokenInvitacionInput] = useState("");
  const [perfilActivo, setPerfilActivo] = useState(null);
  const [organizacionId, setOrganizacionId] = useState(null);
  const [actorIntegranteId, setActorIntegranteId] = useState(null);
  const [usuario, setUsuario] = useState("");
  const [emailUsuario, setEmailUsuario] = useState("");
  const [usuarioId, setUsuarioId] = useState(null);
  const [rolUsuario, setRolUsuario] = useState("miembro");
  const [rolesMusicalesUsuario, setRolesMusicalesUsuario] = useState([]);
  const [sesionIniciada, setSesionIniciada] = useState(false);
  const [emailInput, setEmailInput] = useState("");
  const [passwordInput, setPasswordInput] = useState("");
  const [modoRegistro, setModoRegistro] = useState(false);
  const [modoRecuperacionPassword, setModoRecuperacionPassword] = useState(false);
  const [cambioPasswordTemporal, setCambioPasswordTemporal] = useState(false);
  const [nuevaPassword, setNuevaPassword] = useState("");
  const [confirmarNuevaPassword, setConfirmarNuevaPassword] = useState("");
  const [mensajeAuth, setMensajeAuth] = useState("");
  const [cargandoAuth, setCargandoAuth] = useState(false);
  const [errorAuth, setErrorAuth] = useState("");
  const [errorDatos, setErrorDatos] = useState("");
  const [nombreNuevaOrganizacion, setNombreNuevaOrganizacion] = useState("");
  const [creandoOrganizacion, setCreandoOrganizacion] = useState(false);

  const sincronizarDatosApp = async (rolAcceso = rolUsuario) => {
    if (!organizacionId || !actorIntegranteId) return false;
    const puedeGestionarEquipo = ["propietario", "admin", "admin_sede", "lider"].includes(String(rolAcceso || "").toLowerCase());
    if (!puedeGestionarEquipo) {
      setIntegrantes([]);
      return true;
    }
    const { data: dataInt, error } = await supabase.rpc("soundteam_listar_integrantes_gestion_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
    });
    if (error) {
      setErrorDatos(`No se pudieron cargar los integrantes: ${error.message}`);
      return false;
    }
    setIntegrantes((dataInt || []).map((m) => ({
      id: m.id,
      userId: null,
      tieneCuenta: m.tiene_cuenta === true,
      nombre: m.nombre || "",
      email: m.email ? m.email.trim().toLowerCase() : "",
      sedeId: (m.sede_id || "general").toLowerCase(),
      rolAcceso: (m.rol_acceso || "miembro").toLowerCase(),
      rolesMusicales: m.roles_musicales || [],
      estadoMembresia: (m.estado_membresia || "sin_membresia").toLowerCase(),
    })));
    return true;
  };

  useEffect(() => {
    if (sesionIniciada && organizacionId && actorIntegranteId) sincronizarDatosApp(rolUsuario);
    else setIntegrantes([]);
  }, [sesionIniciada, organizacionId, actorIntegranteId, rolUsuario]);

  const verificarSesionActiva = async (sessionRecibida = undefined) => {
    if (!isSupabaseConfigured) {
      setErrorAuth("Falta configurar EXPO_PUBLIC_SUPABASE_URL y EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY en el entorno de despliegue.");
      return;
    }

    let session = sessionRecibida;
    if (sessionRecibida === undefined) {
      const { data, error } = await supabase.auth.getSession();
      if (error) {
        setErrorAuth(`No se pudo comprobar la sesión: ${error.message}`);
        return;
      }
      session = data.session;
    }

    if (!session?.user?.id || !session.user.email) {
      setSesionIniciada(false);
      setUsuario("");
      setEmailUsuario("");
      setUsuarioId(null);
      setRolUsuario("miembro");
      setRolesMusicalesUsuario([]);
      setPerfilesDisponibles([]);
      setSesionAuthSinPerfil(false);
      setTokenInvitacionInput("");
      setPerfilActivo(null);
      setOrganizacionId(null);
      setActorIntegranteId(null);
      setIntegrantes([]);
      return;
    }

    const appMetadata = session.user.app_metadata || {};
    if (appMetadata.soundteam_must_change_password) {
      const vence = Date.parse(appMetadata.soundteam_temp_password_expires_at || "");
      if (!Number.isFinite(vence) || vence <= Date.now()) {
        await supabase.auth.signOut();
        setSesionIniciada(false);
        setModoRecuperacionPassword(false);
        setCambioPasswordTemporal(false);
        setErrorAuth("Tu contraseña temporal venció. Solicita al administrador una nueva clave temporal.");
        return;
      }
      setCambioPasswordTemporal(true);
      setModoRecuperacionPassword(true);
      setSesionIniciada(false);
      setErrorAuth("");
      setMensajeAuth("Tu administrador te asignó una contraseña temporal. Debes cambiarla para ingresar a SoundTeam.");
      return;
    }
    setCambioPasswordTemporal(false);

    // La identidad puede tener varios perfiles; nunca se elige uno automáticamente.
    const { data: perfiles, error: perfilesError } = await supabase.rpc("soundteam_listar_mis_perfiles_v2");
    if (perfilesError) {
      setErrorAuth(`No se pudieron consultar tus perfiles: ${perfilesError.message}`);
      setSesionIniciada(false);
      return;
    }
    if (!Array.isArray(perfiles) || perfiles.length === 0) {
      setPerfilesDisponibles([]);
      setSesionAuthSinPerfil(true);
      setErrorAuth("");
      setMensajeAuth("Tu cuenta está autenticada, pero aún no tiene un perfil. Pega el token de invitación que te entregó el administrador.");
      setSesionIniciada(false);
      return;
    }
    setErrorAuth("");
    setEmailUsuario(session.user.email.trim().toLowerCase());
    setUsuarioId(session.user.id);
    setPerfilesDisponibles(perfiles);
    setSesionAuthSinPerfil(false);

    // Restaurar solo la selección previamente guardada para esta identidad,
    // después de confirmar que sigue siendo un perfil activo en Supabase.
    let perfilGuardado = null;
    if (Platform.OS === "web" && typeof localStorage !== "undefined") {
      try {
        const guardado = JSON.parse(localStorage.getItem(`soundteam:selected-profile:${session.user.id}`) || "null");
        if (guardado?.organizacion_id && guardado?.integrante_id) {
          perfilGuardado = perfiles.find((p) =>
            p.organizacion_id === guardado.organizacion_id &&
            String(p.integrante_id) === String(guardado.integrante_id)
          ) || null;
        }
      } catch (_) {}
    }
    if (perfilGuardado) {
      await activarPerfilSeleccionado(perfilGuardado);
      return;
    }

    setPerfilActivo(null);
    setOrganizacionId(null);
    setActorIntegranteId(null);
    setSesionIniciada(false);
  };

  useEffect(() => {
    if (esModoProyeccion) return;
    if (!isSupabaseConfigured) {
      setErrorAuth("Configura las variables públicas de Supabase para iniciar SoundTeam.");
      return;
    }

    let mounted = true;
    // Supabase puede emitir SIGNED_IN nuevamente al sincronizar la sesión
    // entre pestañas. No debemos reactivar el perfil si la identidad no cambió:
    // activarPerfilSeleccionado limpia los estados antes de volver a cargarlos.
    const identidadAuthProcesadaRef = { current: null };
    const { data: authListener } = supabase.auth.onAuthStateChange((_event, session) => {
      Promise.resolve().then(() => {
        if (!mounted) return;
        if (_event === "TOKEN_REFRESHED") return;
        if (_event === "PASSWORD_RECOVERY") {
          setCambioPasswordTemporal(session?.user?.app_metadata?.soundteam_must_change_password === true);
          setModoRecuperacionPassword(true);
          setSesionIniciada(false);
          setErrorAuth("");
          setMensajeAuth("");
          return;
        }
        if (_event === "SIGNED_OUT") {
          identidadAuthProcesadaRef.current = null;
          verificarSesionActiva(null);
          return;
        }
        const userId = session?.user?.id || null;
        if ((_event === "INITIAL_SESSION" || _event === "SIGNED_IN") && userId) {
          if (identidadAuthProcesadaRef.current === userId) return;
          identidadAuthProcesadaRef.current = userId;
        }
        verificarSesionActiva(session);
      });
    });

    return () => {
      mounted = false;
      authListener.subscription.unsubscribe();
    };
  }, []);

  const [pestana, setPestana] = useState("inicio");
  const [nombreTema, setNombreTema] = useState("azul");
  const [nombrePerfilInput, setNombrePerfilInput] = useState("");
  const [fotoPerfil, setFotoPerfil] = useState(null);
  const [fotoPerfilRuta, setFotoPerfilRuta] = useState(null);
  const [guardandoPerfil, setGuardandoPerfil] = useState(false);

  const t = TEMAS[nombreTema];
  const sedeActual = SEDES_DISPONIBLES.find((s) => s.id === sedeIdSeleccionada) || SEDES_DISPONIBLES[0];

  const integrantesSeccionEquipo = integrantes.filter((m) => {
    if (sedeIdSeleccionada === "general") return m.sedeId === "general";
    return m.sedeId === sedeIdSeleccionada;
  });
  const integrantesActivosSeccion = integrantesSeccionEquipo.filter((m) => m.estadoMembresia === "activo");
  const integrantesFiltradosSeccion = filtroEstadoIntegrantes === "todos"
    ? integrantesSeccionEquipo
    : integrantesSeccionEquipo.filter((m) => m.estadoMembresia === filtroEstadoIntegrantes);
  const auditoriaFiltrada = auditoriaItems.filter((evento) => {
    const termino = busquedaAuditoria.trim().toLowerCase();
    const texto = [evento.actor_nombre, evento.objetivo_nombre, evento.accion, evento.entidad].filter(Boolean).join(" ").toLowerCase();
    return (!termino || texto.includes(termino)) && (filtroAuditoriaTipo === "todos" || evento.entidad === filtroAuditoriaTipo);
  });

  const nombresMeses = ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"];
  const fechaActualObj = new Date();
  const fechaHoyLocal = `${fechaActualObj.getFullYear()}-${String(fechaActualObj.getMonth() + 1).padStart(2, "0")}-${String(fechaActualObj.getDate()).padStart(2, "0")}`;
  const listaMesesDinamicos = [];

  for (let i = 0; i < 4; i++) {
    const dTarget = new Date(fechaActualObj.getFullYear(), fechaActualObj.getMonth() + i, 1);
    listaMesesDinamicos.push({
      nombre: nombresMeses[dTarget.getMonth()],
      mesIndex: dTarget.getMonth(),
      year: dTarget.getFullYear(),
      key: `${dTarget.getFullYear()}-${dTarget.getMonth()}`,
    });
  }

  const [mesSeleccionadoObj, setMesSeleccionadoObj] = useState(listaMesesDinamicos[0]);
  const [diaSeleccionado, setDiaSeleccionado] = useState(fechaActualObj.getDate());
  const [mostrarCalendarioEventos, setMostrarCalendarioEventos] = useState(false);
  const [serviciosExpandidos, setServiciosExpandidos] = useState({});
  const esDomingoSeleccionado = new Date(mesSeleccionadoObj.year, mesSeleccionadoObj.mesIndex, diaSeleccionado).getDay() === 0;

  const [servicios, setServicios] = useState([]);
  const [serviciosChatFuente, setServiciosChatFuente] = useState([]);
  const serviciosProximos = servicios
    .filter((serv) => String(serv.fecha || "") >= fechaHoyLocal)
    .sort((a, b) => String(a.fecha || "").localeCompare(String(b.fecha || "")))
    .slice(0, 3);

  const cargarServiciosSupabase = async () => {
    if (!sesionIniciada) return;
    if (!organizacionId || !actorIntegranteId) return;
    const { data, error } = await supabase.rpc("soundteam_listar_servicios_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
    });
    if (error) {
      setErrorDatos(`No se pudieron cargar los servicios: ${error.message}`);
      return;
    }
    if (data) {
      setServicios(data.filter((s) => String(s.sede_id || "general").toLowerCase() === String(sedeIdSeleccionada).toLowerCase()).map((s) => ({
        id: s.id,
        fecha: s.fecha,
        titulo: s.titulo,
        observaciones: s.observaciones || "Sin observaciones",
        setlist: s.setlist || [],
        cuposCoros: Number(s.cupos_coros ?? 3),
        ordenBloquesSetlist: s.orden_bloques_setlist || "lenta-rapida",
        voces: s.voces || { principal: "Sin asignar", coros: "Sin asignar" },
        instrumentos: s.instrumentos || { piano: "Sin asignar", guitarra: "Sin asignar", bajo: "Sin asignar", bateria: "Sin asignar" },
        sedeId: s.sede_id,
      })));
    } else {
      setServicios([]);
    }
  };
  
  // Lista independiente para Chat. Supabase RLS restringe miembros y líderes
  // a su sede y permite al administrador global consultar todas las sedes.
  const cargarServiciosChatSupabase = async () => {
    if (!sesionIniciada) return;
    if (!organizacionId || !actorIntegranteId) return;
    const { data, error } = await supabase.rpc("soundteam_listar_servicios_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
    });
    if (error) {
      setErrorDatos(`No se pudieron cargar los chats: ${error.message}`);
      return;
    }
    setServiciosChatFuente((data || []).map((s) => ({
      id: s.id,
      fecha: s.fecha,
      titulo: s.titulo,
      sedeId: s.sede_id,
      voces: s.voces || {},
      instrumentos: s.instrumentos || {},
    })));
  };

  const cargarNotificaciones = async () => {
    if (!sesionIniciada || !organizacionId || !actorIntegranteId) return;
    const { data, error } = await supabase.rpc("soundteam_listar_notificaciones_v1", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
    });
    if (error) {
      console.warn("No se pudieron cargar las notificaciones:", error.message);
      return;
    }
    setNotificaciones(data || []);
  };

  const responderNotificacion = async (notificacionId, respuesta) => {
    if (!actorIntegranteId) return;
    const { error } = await supabase.rpc("soundteam_responder_notificacion_servicio_v1", {
      p_notificacion_id: notificacionId,
      p_actor_integrante_id: actorIntegranteId,
      p_respuesta: respuesta,
    });
    if (error) {
      alert(`No se pudo guardar tu respuesta: ${error.message}`);
      return;
    }
    await cargarNotificaciones();
    await cargarServiciosSupabase();
    alert(respuesta === "aceptado" ? "Participación confirmada." : "Se informó que no puedes asistir.");
  };

  const abrirAsignacionServicio = (servicioId, rol) => {
    setServicioAsignarObjetivo(servicioId);
    setRolAsignarObjetivo(rol);
    setIntegranteAsignarId("");
    setModalAsignarServicioVisible(true);
  };

  const confirmarAsignacionServicio = async () => {
    if (!servicioAsignarObjetivo || !integranteAsignarId || !actorIntegranteId) {
      alert("Selecciona un integrante.");
      return;
    }
    setAsignandoIntegrante(true);
    const { error } = await supabase.rpc("soundteam_asignar_integrante_servicio_v1", {
      p_servicio_id: Number(servicioAsignarObjetivo),
      p_actor_integrante_id: actorIntegranteId,
      p_objetivo_integrante_id: Number(integranteAsignarId),
      p_rol: rolAsignarObjetivo,
    });
    setAsignandoIntegrante(false);
    if (error) {
      alert(`No se pudo programar al integrante: ${error.message}`);
      return;
    }
    setModalAsignarServicioVisible(false);
    await cargarServiciosSupabase();
    alert("Integrante programado. Se generó su notificación de confirmación.");
  };

  const cargarAsignacionesServicio = async (servicioId) => {
    if (!actorIntegranteId) return;
    const { data, error } = await supabase.rpc("soundteam_listar_asignaciones_servicio_v2", {
      p_servicio_id: Number(servicioId),
      p_integrante_id: actorIntegranteId,
    });
    if (!error) setAsignacionesPorServicio(prev => ({ ...prev, [String(servicioId)]: data || [] }));
  };

  useEffect(() => {
    if (sesionIniciada && organizacionId && actorIntegranteId) cargarNotificaciones();
    else setNotificaciones([]);
  }, [sesionIniciada, organizacionId, actorIntegranteId]);

  useEffect(() => {
    if (!sesionIniciada || !organizacionId || !actorIntegranteId) return;
    const canal = supabase
      .channel(`soundteam-notificaciones-${organizacionId}-${actorIntegranteId}`)
      .on("postgres_changes", {
        event: "INSERT",
        schema: "public",
        table: "notificaciones",
        filter: `destinatario_integrante_id=eq.${actorIntegranteId}`,
      }, payload => {
        if (payload.new?.organizacion_id !== organizacionId) return;
        setNotificaciones(prev => [payload.new, ...prev.filter(n => n.id !== payload.new.id)].slice(0, 100));
      })
      .subscribe();
    return () => { supabase.removeChannel(canal); };
  }, [sesionIniciada, organizacionId, actorIntegranteId]);
  
  useEffect(() => {
    if (!sesionIniciada || !actorIntegranteId || !servicios.length) {
      setAsignacionesPorServicio({});
      return;
    }
    let vigente = true;
    Promise.all(servicios.map(async servicio => {
      const { data, error } = await supabase.rpc("soundteam_listar_asignaciones_servicio_v2", {
        p_servicio_id: Number(servicio.id),
        p_integrante_id: actorIntegranteId,
      });
      return [String(servicio.id), error ? [] : (data || [])];
    })).then(resultados => {
      if (vigente) setAsignacionesPorServicio(Object.fromEntries(resultados));
    });
    return () => { vigente = false; };
  }, [servicios, sesionIniciada, actorIntegranteId]);

  useEffect(() => {
    if (sesionIniciada) cargarServiciosSupabase();
  }, [sedeIdSeleccionada, sesionIniciada, organizacionId, actorIntegranteId]);

  useEffect(() => {
    if (sesionIniciada) cargarServiciosChatSupabase();
    else setServiciosChatFuente([]);
  }, [sesionIniciada, organizacionId, actorIntegranteId]);

  const [modalProgramarVisible, setModalProgramarVisible] = useState(false);
  const [modalPostularVisible, setModalPostularVisible] = useState(false);
  const [notificaciones, setNotificaciones] = useState([]);
  const [mostrarNotificaciones, setMostrarNotificaciones] = useState(false);
  const [modalAsignarServicioVisible, setModalAsignarServicioVisible] = useState(false);
  const [servicioAsignarObjetivo, setServicioAsignarObjetivo] = useState(null);
  const [rolAsignarObjetivo, setRolAsignarObjetivo] = useState("");
  const [integranteAsignarId, setIntegranteAsignarId] = useState("");
  const [asignandoIntegrante, setAsignandoIntegrante] = useState(false);
  const [asignacionesPorServicio, setAsignacionesPorServicio] = useState({});
  const [idServicioEditando, setIdServicioEditando] = useState(null);
  const [idServicioPostulando, setIdServicioPostulando] = useState(null);
  const [nombreEvento, setNombreEvento] = useState("");
  const [observaciones, setObservaciones] = useState("");
  const [setlistActivo, setSetlistActivo] = useState([]);
  const [cuposCorosEditando, setCuposCorosEditando] = useState("3");
  const [ordenBloquesEditando, setOrdenBloquesEditando] = useState("lenta-rapida");
  const [cancionLentaSeleccionada, setCancionLentaSeleccionada] = useState("");
  const [cancionRapidaSeleccionada, setCancionRapidaSeleccionada] = useState("");

  const moverCancionArriba = (index) => {
    if (index <= 0) return;
    const actualizado = [...setlistActivo];
    [actualizado[index - 1], actualizado[index]] = [actualizado[index], actualizado[index - 1]];
    setSetlistActivo(actualizado);
  };

  const moverCancionAbajo = (index) => {
    if (index >= setlistActivo.length - 1) return;
    const actualizado = [...setlistActivo];
    [actualizado[index], actualizado[index + 1]] = [actualizado[index + 1], actualizado[index]];
    setSetlistActivo(actualizado);
  };


  const [modoEnVivoActivo, setModoEnVivoActivo] = useState(false);
  const [indiceCancionEnVivo, setIndiceCancionEnVivo] = useState(0);
  const [indiceSeccionEnVivo, setIndiceSeccionEnVivo] = useState(0);
  const [indiceDiapositivaEnVivo, setIndiceDiapositivaEnVivo] = useState(0);
  const [modoPresentacionProyeccion, setModoPresentacionProyeccion] = useState("diapositivas");
  const [proyeccionAbierta, setProyeccionAbierta] = useState(false);
  const [enlaceProyeccion, setEnlaceProyeccion] = useState("");
  const [mensajeProyeccion, setMensajeProyeccion] = useState("");
  const [pantallasSalida, setPantallasSalida] = useState([]);
  const [salidaCongregacion, setSalidaCongregacion] = useState(0);
  const [salidaMusicos, setSalidaMusicos] = useState(0);
  const [salidaCongregacionActiva, setSalidaCongregacionActiva] = useState(true);
  const [musicosEnVideobeam, setMusicosEnVideobeam] = useState(false);
  const [estadoDeteccionPantallas, setEstadoDeteccionPantallas] = useState("No se han detectado pantallas.");
  const [fondoPresetPublico, setFondoPresetPublico] = useState("negro");
  const [fondoImagenPublico, setFondoImagenPublico] = useState("");
  const [fondoOscurecimientoPublico, setFondoOscurecimientoPublico] = useState(48);
  const pantallasSalidaRef = useRef([]);
  const [mensajeInvitacion, setMensajeInvitacion] = useState("");
  const canalProyeccionRef = useRef(null);
  const scrollProyeccionRef = useRef(null);
  const posicionScrollProyeccionRef = useRef(0);
  const indiceCancionProyectadaRef = useRef(null);
  const ventanaProyeccionRef = useRef(null);
  const idProyeccionRef = useRef(null);
  const estadoProyeccionRef = useRef({ modoActivo: false, payload: { letra: "" } });
  const [setlistEnVivoActual, setSetlistEnVivoActual] = useState([]);
  const [repertorio, setRepertorio] = useState([]);
  const [metronomoActivo, setMetronomoActivo] = useState(false);
  const [pulsoActivo, setPulsoActivo] = useState(false);
  const [bpmClick, setBpmClick] = useState(120);
  const [compasClick, setCompasClick] = useState("4/4");
  const [figuraClick, setFiguraClick] = useState("negra");
  const [acentosClickActivos, setAcentosClickActivos] = useState(true);
  const [controlesClickAbiertos, setControlesClickAbiertos] = useState(true);
  const [volumenClick, setVolumenClick] = useState(70);
  const [paneoClick, setPaneoClick] = useState(0);
  const [errorClick, setErrorClick] = useState("");
  const [cuentaEntrada, setCuentaEntrada] = useState(null);

  const audioContextRef = useRef(null);
  const [guiasVocalesSecciones, setGuiasVocalesSecciones] = useState(() => {
    if (Platform.OS !== "web" || typeof window === "undefined") return {};
    try { return JSON.parse(window.localStorage.getItem("soundteam_guias_vocales_v1") || "{}"); }
    catch (_) { return {}; }
  });
  const [paneoGuiaVocal, setPaneoGuiaVocal] = useState(0);
  const [volumenGuiaVocal, setVolumenGuiaVocal] = useState(70);
  const [cuentaEntradaSeccion, setCuentaEntradaSeccion] = useState(null);
  const intervaloEntradaSeccionRef = useRef(null);
  const audioGuiaVocalRef = useRef(null);
  const anchoBarraVolumenGuiaRef = useRef(1);
  const anchoBarraVolumenClickRef = useRef(1);
  useEffect(() => {
    if (audioGuiaVocalRef.current) audioGuiaVocalRef.current.volume = Math.max(0, Math.min(1, volumenGuiaVocal / 100));
  }, [volumenGuiaVocal]);
  const schedulerClickRef = useRef(null);
  const siguientePulsoRef = useRef(0);
  const numeroPulsoRef = useRef(0);
  const pulsoVisualTimeoutRef = useRef(null);
  const sonidosProgramadosRef = useRef(new Set());
  const [avanceAutomaticoActivo, setAvanceAutomaticoActivo] = useState(false);
  const [semitonosEnVivo, setSemitonosEnVivo] = useState(0);
  const [modoNashvilleEnVivo, setModoNashvilleEnVivo] = useState(false);
  const [panelSalidasAbierto, setPanelSalidasAbierto] = useState(false);
  const [panelAparienciaAbierto, setPanelAparienciaAbierto] = useState(false);
  const [panelControlMusicalAbierto, setPanelControlMusicalAbierto] = useState(true);
  const [panelFondoAbierto, setPanelFondoAbierto] = useState(false);
  const [panelMidiAbierto, setPanelMidiAbierto] = useState(false);
  const [modoVisualizacionProyeccion, setModoVisualizacionProyeccion] = useState("letras");
  const [midiConectado, setMidiConectado] = useState(false);
  const [mensajeMidi, setMensajeMidi] = useState("Control MIDI sin conectar");
  const [accionAprendiendoMidi, setAccionAprendiendoMidi] = useState(null);
  const [asignacionesMidi, setAsignacionesMidi] = useState(() => {
    if (typeof window === "undefined") return {};
    try { return JSON.parse(window.localStorage.getItem("soundteam-midi-mapping") || "{}"); }
    catch (_) { return {}; }
  });
  const midiAccessRef = useRef(null);

  useEffect(() => {
    setIndiceSeccionEnVivo(0);
    setIndiceDiapositivaEnVivo(0);
  }, [indiceCancionEnVivo]);


  useEffect(() => {
    setSemitonosEnVivo(0);
    setModoNashvilleEnVivo(false);
  }, [indiceCancionEnVivo]);


    // Parámetros sincronizados sin reiniciar el scheduler al cambiar controles.
    const parametrosClickRef = useRef({
      bpm: 120,
      compas: "4/4",
      figura: "negra",
      acentos: true,
      volumen: 70,
      paneo: 0
    });
    const transicionClickRef = useRef(null);

    parametrosClickRef.current = {
      bpm: bpmClick,
      compas: compasClick,
      figura: figuraClick,
      acentos: acentosClickActivos,
      volumen: volumenClick,
      paneo: paneoClick
    };

    const obtenerPulsosPorCompas = (compas) =>
      compas === "2/4" ? 2 :
      compas === "3/4" ? 3 :
      compas === "6/8" ? 6 : 4;

    const obtenerParametrosCancion = (cancion = {}) => {
      const cancionRepositorio = repertorio.find(r =>
        r.titulo && cancion.titulo &&
        obtenerClaveTituloCancion(r.titulo) === obtenerClaveTituloCancion(cancion.titulo)
      ) || {};
      const bpmLeido = parseInt(cancionRepositorio.bpm ?? cancion.bpm, 10);
      const compasFuente = cancionRepositorio.compas || cancion.compas;
      const compasLeido = ["2/4", "3/4", "4/4", "6/8"].includes(compasFuente)
        ? compasFuente
        : "4/4";

      return {
        bpm: Number.isFinite(bpmLeido)
          ? Math.min(300, Math.max(30, bpmLeido))
          : 120,
        compas: compasLeido
      };
    };

    // Cancela únicamente sonidos que todavía no han comenzado.
    const cancelarSonidosFuturos = () => {
      const contexto = audioContextRef.current;
      if (!contexto) return;

      const ahora = contexto.currentTime;

      Array.from(sonidosProgramadosRef.current).forEach(sonido => {
        if (sonido.tiempo > ahora) {
          if (sonido.timeoutVisual) clearTimeout(sonido.timeoutVisual);
          if (sonido.timeoutApagar) clearTimeout(sonido.timeoutApagar);

          try {
            sonido.oscilador.stop();
          } catch (_) {}

          sonidosProgramadosRef.current.delete(sonido);
        }
      });
    };

    // Anterior y Siguiente usan la misma lógica de transición.
    const cambiarCancionEnVivo = (direccion) => {
      const nuevoIndice = Math.max(
        0,
        Math.min(
          setlistEnVivoActual.length - 1,
          indiceCancionEnVivo + direccion
        )
      );

      if (nuevoIndice === indiceCancionEnVivo) return;

      const destino = setlistEnVivoActual[nuevoIndice] || {};
      const parametrosDestino = obtenerParametrosCancion(destino);
      const parametrosActuales = parametrosClickRef.current;

      const cambiaRitmo =
        parametrosDestino.bpm !== parametrosActuales.bpm ||
        parametrosDestino.compas !== parametrosActuales.compas;

      if (transicionClickRef.current) return;

      if (metronomoActivo && cambiaRitmo) {
        cancelarSonidosFuturos();

        const contextoAudio = audioContextRef.current;
        if (contextoAudio && contextoAudio.state === "running") {
          siguientePulsoRef.current = contextoAudio.currentTime + 0.08;
        }
        const totalPulsos = obtenerPulsosPorCompas(parametrosDestino.compas);
        transicionClickRef.current = {
          restantes: totalPulsos,
          total: totalPulsos,
          destinoIndice: nuevoIndice
        };
        setCuentaEntrada(null);
        numeroPulsoRef.current = 0;
      } else {
        transicionClickRef.current = null;
        setCuentaEntrada(null);
        setIndiceCancionEnVivo(nuevoIndice);
      }

      parametrosClickRef.current = {
        ...parametrosClickRef.current,
        ...parametrosDestino
      };

      setBpmClick(parametrosDestino.bpm);
      setCompasClick(parametrosDestino.compas);
    };

    const navegarDiapositivaEnVivo = (direccion, indiceDirecto = null) => {
      const cancion = setlistEnVivoActual[indiceCancionEnVivo] || {};
      const objetoRepo = repertorio.find(r => r.titulo && cancion.titulo && r.titulo.toLowerCase() === cancion.titulo.toLowerCase()) || {};
      const diapositivas = obtenerDiapositivasCancionEnVivo(objetoRepo.letra || cancion.letra || "");
      const indiceActual = diapositivas.findIndex(slide => slide.indiceSeccion === indiceSeccionEnVivo && slide.indiceDiapositiva === indiceDiapositivaEnVivo);
      const base = indiceActual >= 0 ? indiceActual : 0;
      const destino = Math.max(0, Math.min(diapositivas.length - 1, indiceDirecto == null ? base + direccion : indiceDirecto));
      const slideDestino = diapositivas[destino];
      if (!slideDestino) return;
      setIndiceSeccionEnVivo(slideDestino.indiceSeccion);
      setIndiceDiapositivaEnVivo(slideDestino.indiceDiapositiva);
    };

    const obtenerClaveGuiaVocal = (cancion, seccion) =>
      `${normalizarTituloCancion(cancion?.titulo || "cancion").toLowerCase()}::${String(seccion?.abreviatura || seccion?.titulo || "seccion").toLowerCase()}`;

    const reproducirGuiaVocal = async (guia) => {
      if (!guia?.dataUrl || Platform.OS !== "web" || typeof window === "undefined") return;
      try {
        if (audioGuiaVocalRef.current) {
          audioGuiaVocalRef.current.pause();
          audioGuiaVocalRef.current = null;
        }
        const audio = new Audio(guia.dataUrl);
        audio.volume = Math.max(0, Math.min(1, volumenGuiaVocal / 100));
        audioGuiaVocalRef.current = audio;
        const AudioContextWeb = window.AudioContext || window.webkitAudioContext;
        if (AudioContextWeb && audio.canPlayType) {
          const contexto = new AudioContextWeb();
          const fuente = contexto.createMediaElementSource(audio);
          if (contexto.createStereoPanner) {
            const paneador = contexto.createStereoPanner();
            paneador.pan.value = Math.max(-1, Math.min(1, paneoGuiaVocal / 100));
            fuente.connect(paneador);
            paneador.connect(contexto.destination);
          } else {
            fuente.connect(contexto.destination);
          }
          audio.onended = () => { contexto.close().catch(() => {}); };
          await contexto.resume();
        }
        await audio.play();
      } catch (error) {
        console.warn("No se pudo reproducir la guía vocal:", error);
      }
    };

    const seleccionarSeccionConEntrada = (indice, seccion) => {
      if (rolUsuario !== "propietario") {
        setIndiceSeccionEnVivo(indice);
        setIndiceDiapositivaEnVivo(0);
        return;
      }
      if (intervaloEntradaSeccionRef.current) clearInterval(intervaloEntradaSeccionRef.current);
      setCuentaEntradaSeccion({ restantes: 4, indice, etiqueta: seccion?.titulo || seccion?.abreviatura || "Sección" });
      const cancion = setlistEnVivoActual[indiceCancionEnVivo] || {};
      const guia = guiasVocalesSecciones[obtenerClaveGuiaVocal(cancion, seccion)];
      if (guia?.dataUrl) reproducirGuiaVocal(guia);
      let restantes = 4;
      const duracionPulso = 60000 / Math.max(30, Number(bpmClick) || 120);
      intervaloEntradaSeccionRef.current = setInterval(() => {
        restantes -= 1;
        if (restantes <= 0) {
          clearInterval(intervaloEntradaSeccionRef.current);
          intervaloEntradaSeccionRef.current = null;
          setIndiceSeccionEnVivo(indice);
          setIndiceDiapositivaEnVivo(0);
          setCuentaEntradaSeccion(null);
        } else {
          setCuentaEntradaSeccion({ restantes, indice, etiqueta: seccion?.titulo || seccion?.abreviatura || "Sección" });
        }
      }, duracionPulso);
    };

    const guardarGuiaVocalSeccion = (clave, dataUrl, nombre) => {
      setGuiasVocalesSecciones(actual => {
        const siguiente = { ...actual, [clave]: { dataUrl, nombre, actualizada: new Date().toISOString() } };
        try { window.localStorage.setItem("soundteam_guias_vocales_v1", JSON.stringify(siguiente)); }
        catch (_) { setMensajeProyeccion("No hay espacio local suficiente para guardar este audio. Usa una grabación más corta."); }
        return siguiente;
      });
    };

    const cargarGuiaVocalSeccion = (seccion) => {
      if (Platform.OS !== "web" || typeof document === "undefined") return;
      const cancion = setlistEnVivoActual[indiceCancionEnVivo] || {};
      const clave = obtenerClaveGuiaVocal(cancion, seccion);
      const selector = document.createElement("input");
      selector.type = "file";
      selector.accept = "audio/mpeg,audio/wav,audio/mp3,.mp3,.wav";
      selector.onchange = () => {
        const archivo = selector.files?.[0];
        if (!archivo) return;
        if (!/^audio\/(mpeg|wav|x-wav)$/.test(archivo.type) && !/\.(mp3|wav)$/i.test(archivo.name)) {
          setMensajeProyeccion("Formato no válido. Selecciona un archivo MP3 o WAV.");
          return;
        }
        if (archivo.size > 1500000) {
          setMensajeProyeccion("La guía vocal debe pesar máximo 1,5 MB. Usa un audio corto y optimizado.");
          return;
        }
        const lector = new FileReader();
        lector.onload = () => guardarGuiaVocalSeccion(clave, String(lector.result), archivo.name);
        lector.onerror = () => setMensajeProyeccion("No se pudo leer el archivo de audio.");
        lector.readAsDataURL(archivo);
      };
      selector.click();
    };

    const eliminarGuiaVocalSeccion = (seccion) => {
      const cancion = setlistEnVivoActual[indiceCancionEnVivo] || {};
      const clave = obtenerClaveGuiaVocal(cancion, seccion);
      setGuiasVocalesSecciones(actual => {
        const siguiente = { ...actual };
        delete siguiente[clave];
        try { window.localStorage.setItem("soundteam_guias_vocales_v1", JSON.stringify(siguiente)); } catch (_) {}
        return siguiente;
      });
    };

    const navegarSeccionEnVivo = (direccion) => {
      const cancion = setlistEnVivoActual[indiceCancionEnVivo] || {};
      const objetoRepo = repertorio.find(r =>
        r.titulo && cancion.titulo && r.titulo.toLowerCase() === cancion.titulo.toLowerCase()
      ) || {};
      const letra = objetoRepo.letra || cancion.letra || "";
      const secciones = obtenerSeccionesEnVivo(letra);
      const destino = Math.max(0, Math.min(Math.max(0, secciones.length - 1), indiceSeccionEnVivo + direccion));
      const seccion = secciones[destino];
      if (seccion) seleccionarSeccionConEntrada(destino, seccion);
    };

    const ejecutarAccionControl = (accion) => {
      if (!modoEnVivoActivo) return;
      if (accion === "diapositivaAnterior") navegarDiapositivaEnVivo(-1);
      else if (accion === "diapositivaSiguiente") navegarDiapositivaEnVivo(1);
      else if (accion === "seccionAnterior") navegarSeccionEnVivo(-1);
      else if (accion === "seccionSiguiente") navegarSeccionEnVivo(1);
      else if (accion === "cancionAnterior") cambiarCancionEnVivo(-1);
      else if (accion === "cancionSiguiente") cambiarCancionEnVivo(1);
    };

    const conectarControlMidi = async () => {
      if (rolUsuario !== "propietario") return;
      if (Platform.OS !== "web" || typeof navigator === "undefined" || !navigator.requestMIDIAccess) {
        setMensajeMidi("Este navegador no admite MIDI Web. Puedes usar las flechas del teclado o los botones.");
        return;
      }
      try {
        const acceso = await navigator.requestMIDIAccess();
        midiAccessRef.current = acceso;
        setMidiConectado(true);
        setMensajeMidi("MIDI disponible. Pulsa «Aprender» y luego el pedal que quieras asignar.");
      } catch (_) {
        setMensajeMidi("No se pudo acceder al dispositivo MIDI. Revisa los permisos del navegador.");
      }
    };

    useEffect(() => {
      if (rolUsuario !== "propietario" || typeof window === "undefined") return;
      const manejarTecla = (evento) => {
        if (!modoEnVivoActivo) return;
        const objetivo = evento.target;
        const etiqueta = String(objetivo?.tagName || "").toLowerCase();
        if (["input", "textarea", "select"].includes(etiqueta) || objetivo?.isContentEditable) return;
        const acciones = {
          PageUp: "diapositivaAnterior",
          PageDown: "diapositivaSiguiente",
          ArrowUp: "seccionAnterior",
          ArrowDown: "seccionSiguiente",
          ArrowLeft: "cancionAnterior",
          ArrowRight: "cancionSiguiente"
        };
        const accion = acciones[evento.key];
        if (!accion || evento.repeat) return;
        evento.preventDefault();
        ejecutarAccionControl(accion);
      };
      window.addEventListener("keydown", manejarTecla);
      return () => window.removeEventListener("keydown", manejarTecla);
    }, [rolUsuario, modoEnVivoActivo, indiceCancionEnVivo, indiceSeccionEnVivo, setlistEnVivoActual, repertorio]);

    useEffect(() => {
      if (rolUsuario !== "propietario" || typeof window === "undefined") return;
      try { window.localStorage.setItem("soundteam-midi-mapping", JSON.stringify(asignacionesMidi)); } catch (_) {}
    }, [asignacionesMidi]);

    useEffect(() => {
      if (rolUsuario !== "propietario") return;
      const acceso = midiAccessRef.current;
      if (!acceso) return;
      const entradas = Array.from(acceso.inputs.values());
      const manejarMensajeMidi = (evento) => {
        const [estado, nota, velocidad] = evento.data || [];
        if ((estado & 0xf0) !== 0x90 || !velocidad) return;
        if (accionAprendiendoMidi) {
          setAsignacionesMidi(actual => ({ ...actual, [accionAprendiendoMidi]: nota }));
          setMensajeMidi(`Pedal asignado: nota MIDI ${nota}.`);
          setAccionAprendiendoMidi(null);
          return;
        }
        const accion = Object.keys(asignacionesMidi).find(clave => Number(asignacionesMidi[clave]) === Number(nota));
        if (accion) ejecutarAccionControl(accion);
      };
      entradas.forEach(entrada => { entrada.onmidimessage = manejarMensajeMidi; });
      acceso.onstatechange = () => {
        setMensajeMidi("Dispositivo MIDI actualizado. Si no responde, vuelve a conectar el controlador.");
      };
      return () => {
        entradas.forEach(entrada => { if (entrada.onmidimessage === manejarMensajeMidi) entrada.onmidimessage = null; });
      };
    }, [rolUsuario, midiConectado, accionAprendiendoMidi, asignacionesMidi, modoEnVivoActivo, indiceCancionEnVivo, indiceSeccionEnVivo, setlistEnVivoActual, repertorio]);

    // Carga BPM y compás de la canción seleccionada.
    useEffect(() => {
      const cancion = setlistEnVivoActual[indiceCancionEnVivo] || {};
      const parametros = obtenerParametrosCancion(cancion);

      setBpmClick(parametros.bpm);
      setCompasClick(parametros.compas);
    }, [indiceCancionEnVivo, setlistEnVivoActual, repertorio]);

    // El audio se crea al pulsar Iniciar, respetando las restricciones del navegador.
    const alternarMetronomo = async () => {
      if (metronomoActivo) {
        setMetronomoActivo(false);
        setPulsoActivo(false);
        if (transicionClickRef.current?.destinoIndice != null) {
          setIndiceCancionEnVivo(transicionClickRef.current.destinoIndice);
        }
        transicionClickRef.current = null;
        setCuentaEntrada(null);
        if (audioContextRef.current) {
          try { await audioContextRef.current.suspend(); } catch (_) {}
        }
        return;
      }

      if (Platform.OS !== "web" || typeof window === "undefined") {
        setErrorClick("El sonido del click está disponible en la versión web.");
        return;
      }

      try {
        const AudioContextWeb = window.AudioContext || window.webkitAudioContext;
        if (!AudioContextWeb) {
          setErrorClick("Este navegador no admite el audio necesario para el metrónomo.");
          return;
        }

        if (!audioContextRef.current || audioContextRef.current.state === "closed") {
          audioContextRef.current = new AudioContextWeb();
        }

        await audioContextRef.current.resume();
        siguientePulsoRef.current = audioContextRef.current.currentTime + 0.05;
        numeroPulsoRef.current = 0;
        transicionClickRef.current = null;
        setCuentaEntrada(null);
        setErrorClick("");
        setMetronomoActivo(true);
      } catch (error) {
        setErrorClick("No se pudo iniciar el audio. Comprueba los permisos del navegador.");
        console.error("Error iniciando metrónomo:", error);
      }
    };

    // Scheduler estable: los cambios de BPM, compás, volumen y paneo no lo reinician.
    useEffect(() => {
      if (!metronomoActivo || !audioContextRef.current) return;

      const contexto = audioContextRef.current;

      const programarSonido = (tiempo, tipoAcento, parametros) => {
        const oscilador = contexto.createOscillator();
        const ganancia = contexto.createGain();
        const acentoFuerte = tipoAcento === "fuerte";
        const acentoSecundario = tipoAcento === "secundario";

        oscilador.type = "sine";
        oscilador.frequency.setValueAtTime(
          acentoFuerte ? 1250 : acentoSecundario ? 1050 : 850,
          tiempo
        );

        const nivel = Math.max(
          0.0001,
          (parametros.volumen / 100) *
            (acentoFuerte ? 0.9 : acentoSecundario ? 0.78 : 0.55)
        );
        ganancia.gain.setValueAtTime(0.0001, tiempo);
        ganancia.gain.linearRampToValueAtTime(nivel, tiempo + 0.005);
        ganancia.gain.exponentialRampToValueAtTime(0.0001, tiempo + 0.075);

        if (contexto.createStereoPanner) {
          const paneador = contexto.createStereoPanner();
          paneador.pan.setValueAtTime(parametros.paneo, tiempo);
          oscilador.connect(ganancia);
          ganancia.connect(paneador);
          paneador.connect(contexto.destination);
        } else {
          oscilador.connect(ganancia);
          ganancia.connect(contexto.destination);
        }

        const sonidoProgramado = {
          oscilador,
          tiempo,
          timeoutVisual: null,
          timeoutApagar: null
        };

        sonidosProgramadosRef.current.add(sonidoProgramado);

        oscilador.onended = () => {
          sonidosProgramadosRef.current.delete(sonidoProgramado);
        };

        oscilador.start(tiempo);
        oscilador.stop(tiempo + 0.08);

        const demora = Math.max(0, (tiempo - contexto.currentTime) * 1000);
        sonidoProgramado.timeoutVisual = setTimeout(() => {
          sonidoProgramado.timeoutVisual = null;
          setPulsoActivo(true);

          if (pulsoVisualTimeoutRef.current) {
            clearTimeout(pulsoVisualTimeoutRef.current);
          }

          sonidoProgramado.timeoutApagar = setTimeout(() => {
            setPulsoActivo(false);
            sonidoProgramado.timeoutApagar = null;
          }, 110);

          pulsoVisualTimeoutRef.current = sonidoProgramado.timeoutApagar;
        }, demora);
      };

      const revisarAgenda = () => {
        if (contexto.state !== "running") return;

        while (siguientePulsoRef.current < contexto.currentTime + 0.12) {
          const parametros = parametrosClickRef.current;
          const pulsosPorCompas = obtenerPulsosPorCompas(parametros.compas);
          // La figura determina cuánto avanza cada click respecto al pulso base.
          // En 6/8, la negra con puntillo cubre los dos grupos de tres corcheas.
          const pasoFigura = parametros.figura === "redonda" ? 4
            : parametros.figura === "blanca" ? 2
              : parametros.figura === "negraPuntillo"
                ? (parametros.compas === "6/8" ? 3 : 1.5)
                : parametros.figura === "corchea" ? 0.5
                  : parametros.figura === "semicorchea" ? 0.25
                    : 1;
          const posicionPulso = ((numeroPulsoRef.current % pulsosPorCompas) + pulsosPorCompas) % pulsosPorCompas;
          // En 6/8 se agrupan los seis pulsos en dos tiempos compuestos (3+3).
          // El primer pulso lleva acento fuerte y el cuarto uno secundario.
          const tipoAcento = !parametros.acentos
            ? "normal"
            : posicionPulso === 0
              ? "fuerte"
              : parametros.compas === "6/8" && Math.abs(posicionPulso - 3) < 0.001
                ? "secundario"
                : "normal";

          programarSonido(siguientePulsoRef.current, tipoAcento, parametros);

          const transicion = transicionClickRef.current;
          if (transicion) {
            const avanceCuenta = pasoFigura < 1
              ? (Number.isInteger(posicionPulso) ? 1 : 0)
              : Math.max(1, Math.round(pasoFigura));
            if (avanceCuenta > 0) {
              const numeroCuenta = transicion.total - transicion.restantes + 1;
              setCuentaEntrada({ actual: numeroCuenta, total: transicion.total });
              transicion.restantes -= avanceCuenta;
            }

            if (transicion.restantes <= 0) {
              const destinoIndice = transicion.destinoIndice;
              const tiempoInicioCancion = siguientePulsoRef.current + (60 / parametros.bpm) * pasoFigura;
              const demoraInicio = Math.max(
                0,
                (tiempoInicioCancion - contexto.currentTime) * 1000
              );

              transicionClickRef.current = null;
              numeroPulsoRef.current = 0;

              setTimeout(() => {
                setIndiceCancionEnVivo(destinoIndice);
                setCuentaEntrada(null);
              }, demoraInicio);
            } else {
              numeroPulsoRef.current =
                (numeroPulsoRef.current + pasoFigura) % pulsosPorCompas;
            }
          } else {
            numeroPulsoRef.current =
              (numeroPulsoRef.current + pasoFigura) % pulsosPorCompas;
          }

          siguientePulsoRef.current += (60 / parametros.bpm) * pasoFigura;
        }
      };

      revisarAgenda();
      schedulerClickRef.current = setInterval(revisarAgenda, 25);

      return () => {
        if (schedulerClickRef.current) {
          clearInterval(schedulerClickRef.current);
          schedulerClickRef.current = null;
        }
      };
    }, [metronomoActivo]);
  // Limpieza de recursos de audio al salir de la pantalla.
  useEffect(() => {
    return () => {
      if (schedulerClickRef.current) clearInterval(schedulerClickRef.current);
      if (pulsoVisualTimeoutRef.current) clearTimeout(pulsoVisualTimeoutRef.current);
      sonidosProgramadosRef.current.forEach(sonido => {
        if (sonido.timeoutVisual) clearTimeout(sonido.timeoutVisual);
        if (sonido.timeoutApagar) clearTimeout(sonido.timeoutApagar);
        try {
          sonido.oscilador.stop();
        } catch (_) {}
      });
      sonidosProgramadosRef.current.clear();

      if (audioContextRef.current && audioContextRef.current.state !== "closed") {
        audioContextRef.current.close().catch(() => {});
      }
    };
  }, []);



  const [modalMiembroVisible, setModalMiembroVisible] = useState(false);
  const [idMiembroEditando, setIdMiembroEditando] = useState(null);
  const [sedeDestinoNuevo, setSedeDestinoNuevo] = useState("general");
  const [nombreNuevoMiembro, setNombreNuevoMiembro] = useState("");
  const [emailNuevoMiembro, setEmailNuevoMiembro] = useState("");
  const [rolAccesoNuevo, setRolAccesoNuevo] = useState("miembro");
  const [rolesMusicalesNuevo, setRolesMusicalesNuevo] = useState([]);
  const [generandoClaveTemporalId, setGenerandoClaveTemporalId] = useState(null);

  const [importandoCancionesCongregacionales, setImportandoCancionesCongregacionales] = useState(false);
  const [notasRepertorioAbiertas, setNotasRepertorioAbiertas] = useState({});
  const [busquedaRepertorio, setBusquedaRepertorio] = useState("");
  const [filtroTipoRepertorio, setFiltroTipoRepertorio] = useState("todos");

  const obtenerSeccionesEnVivo = (letra) => {
    const encabezado = /^\s*\[(INTRO(?:DUCCIÓN)?|V\s*\d+|ESTROFA(?:\s*\d+)?|VERSO(?:\s*\d+)?|CORO(?:\s*\d+)?|ECO|ESTRIBILLO|PRE[\s-]?CORO|POST[\s-]?CORO|PUENTE(?:\s*\d+)?|INTERLUDIO|INSTRUMENTAL|FINAL|OUTRO|CODA|VUELTA|VAMP|BREAKDOWN|TAG)\]\s*$/i;
    const lineas = String(letra || "").replace(/\r/g, "").split("\n");
    const secciones = [];
    let actual = { titulo: "", lineas: [] };

    lineas.forEach(linea => {
      const match = linea.trim().match(encabezado);
      if (match) {
        if (actual.lineas.some(texto => texto.trim())) secciones.push(actual);
        actual = { titulo: match[1].replace(/\s+/g, " ").toUpperCase(), lineas: [] };
      } else {
        actual.lineas.push(linea);
      }
    });

    if (actual.lineas.some(texto => texto.trim()) || secciones.length === 0) secciones.push(actual);

    return secciones.map((seccion, index) => {
      const titulo = seccion.titulo.toUpperCase();
      let abreviatura = titulo ? titulo.slice(0, 3) : "LETRA";
      if (/^(ESTROFA|VERSO|V)\s*(\d+)?$/.test(titulo)) abreviatura = "V" + ((titulo.match(/\d+/) || [index + 1])[0]);
      else if (/CORO|ESTRIBILLO/.test(titulo)) abreviatura = "C";
      else if (/PRE/.test(titulo)) abreviatura = "PC";
      else if (/POST/.test(titulo)) abreviatura = "PoC";
      else if (/PUENTE/.test(titulo)) abreviatura = "P";
      else if (/INTRO/.test(titulo)) abreviatura = "IN";
      else if (/INTERLUDIO/.test(titulo)) abreviatura = "INT";
      else if (/INSTRUMENTAL/.test(titulo)) abreviatura = "I";
      else if (/OUTRO/.test(titulo)) abreviatura = "O";
      else if (/FINAL/.test(titulo)) abreviatura = "F";
      else if (/CODA/.test(titulo)) abreviatura = "T";
      else if (/VUELTA/.test(titulo)) abreviatura = "Vu";
      else if (/VAMP/.test(titulo)) abreviatura = "Va";
      else if (/BREAKDOWN/.test(titulo)) abreviatura = "BD";
      return { ...seccion, abreviatura, letra: seccion.lineas.join("\n").trim() };
    });
  };

  const dividirEnDiapositivas = (texto, maxLineas = 4, maxCaracteres = 190) => {
    const lineas = String(texto || "").replace(/\r/g, "").split("\n");
    const diapositivas = [];
    let bloque = [];
    let caracteres = 0;
    lineas.forEach(linea => {
      const siguienteCaracteres = caracteres + linea.length;
      if (bloque.length && (bloque.length >= maxLineas || siguienteCaracteres > maxCaracteres)) {
        const contenido = bloque.join("\n").trim();
        if (contenido) diapositivas.push(contenido);
        bloque = [];
        caracteres = 0;
      }
      bloque.push(linea);
      caracteres += linea.length;
    });
    const ultimo = bloque.join("\n").trim();
    if (ultimo) diapositivas.push(ultimo);
    return diapositivas.length ? diapositivas : [""];
  };

  const obtenerDiapositivasCancionEnVivo = (letra) =>
    obtenerSeccionesEnVivo(letra).flatMap((seccion, indiceSeccion) =>
      dividirEnDiapositivas(seccion.letra || "").map((contenido, indiceDiapositiva) => ({
        indiceSeccion, indiceDiapositiva, tituloSeccion: seccion.titulo || "", contenido
      }))
    );

  const estilosFondosPublico = {
    negro: { backgroundColor: "#000000" },
    azul: { backgroundColor: "#07152D", backgroundImage: "linear-gradient(135deg, #07152D 0%, #123B68 52%, #050B18 100%)" },
    violeta: { backgroundColor: "#160D2E", backgroundImage: "linear-gradient(135deg, #160D2E 0%, #43206E 52%, #080D20 100%)" },
    amanecer: { backgroundColor: "#281326", backgroundImage: "linear-gradient(135deg, #281326 0%, #873F46 48%, #17213C 100%)" },
    naturaleza: { backgroundColor: "#071B19", backgroundImage: "linear-gradient(135deg, #071B19 0%, #174B3E 52%, #06111B 100%)" },
    abstracto: { backgroundColor: "#10182B", backgroundImage: "radial-gradient(circle at 18% 20%, rgba(62, 105, 180, 0.75), transparent 42%), radial-gradient(circle at 82% 78%, rgba(119, 62, 158, 0.65), transparent 44%), linear-gradient(135deg, #080D1B, #18233E)" }
  };

  useEffect(() => {
    if (!organizacionId || Platform.OS !== "web" || typeof localStorage === "undefined") return;
    try {
      const guardado = JSON.parse(localStorage.getItem(`soundteam:projection-background:${organizacionId}`) || "null");
      if (guardado) {
        setFondoPresetPublico(guardado.preset || "negro");
        setFondoImagenPublico(guardado.image || "");
        setFondoOscurecimientoPublico(Number.isFinite(guardado.darkness) ? guardado.darkness : 48);
      }
    } catch (_) {}
  }, [organizacionId]);

  const guardarFondoPublico = (cambios = {}) => {
    const siguiente = {
      preset: cambios.preset ?? fondoPresetPublico,
      image: cambios.image ?? fondoImagenPublico,
      darkness: cambios.darkness ?? fondoOscurecimientoPublico
    };
    setFondoPresetPublico(siguiente.preset);
    setFondoImagenPublico(siguiente.image);
    setFondoOscurecimientoPublico(siguiente.darkness);
    if (organizacionId && Platform.OS === "web" && typeof localStorage !== "undefined") {
      try {
        localStorage.setItem(`soundteam:projection-background:${organizacionId}`, JSON.stringify(siguiente));
      } catch (_) {
        setMensajeProyeccion("No se pudo guardar el fondo en este navegador. Prueba con una imagen más liviana.");
      }
    }
  };

  const seleccionarImagenFondoPublico = async () => {
    try {
      const resultado = await ImagePicker.launchImageLibraryAsync({
        mediaTypes: ImagePicker.MediaTypeOptions.Images,
        allowsEditing: true,
        aspect: [16, 9],
        quality: 0.2,
        base64: true
      });
      if (resultado.canceled || !resultado.assets?.[0]?.base64) return;
      const imagen = resultado.assets[0];
      const uri = `data:${imagen.mimeType || "image/jpeg"};base64,${imagen.base64}`;
      if (uri.length > 230000) {
        setMensajeProyeccion("La imagen supera el límite de 170 KB. Recórtala en formato horizontal 16:9 y vuelve a cargarla; se recomienda JPG.");
        return;
      }
      guardarFondoPublico({ image: uri, preset: "personalizado" });
      setMensajeProyeccion("Fondo personalizado listo. Se enviará a la pantalla del público.");
    } catch (error) {
      setMensajeProyeccion("No se pudo cargar la imagen: " + (error?.message || "inténtalo de nuevo."));
    }
  };

  const construirEstadoProyeccion = () => {
    const cancionActual = setlistEnVivoActual[indiceCancionEnVivo] || {};
    const objetoRepo = repertorio.find(r =>
      r.titulo && cancionActual.titulo &&
      obtenerClaveTituloCancion(r.titulo) === obtenerClaveTituloCancion(cancionActual.titulo)
    ) || {};
    const letraOriginal = objetoRepo.letra || cancionActual.letra || "[INTRO]\nLetra no disponible en biblioteca.";
    // La proyección siempre conserva la tonalidad original: la transposición/Nashville
    // pertenece exclusivamente a la vista de trabajo del músico.
    const encabezadoSeccion = /^\s*\[(?:INTRO(?:DUCCIÓN)?|V\s*\d+|ESTROFA(?:\s*\d+)?|VERSO(?:\s*\d+)?|CORO(?:\s*\d+)?|ESTRIBILLO|PRE[- ]?CORO|POST[- ]?CORO|PUENTE(?:\s*\d+)?|INTERLUDIO|INSTRUMENTAL|FINAL|OUTRO|CODA|VUELTA|VAMP|BREAKDOWN|TAG)\]\s*$/i;
    const letraSinAcordes = String(letraOriginal)
      .split(/\r?\n/)
      .map(linea => encabezadoSeccion.test(linea) ? linea : linea.replace(/\[[^\]]+\]/g, ""))
      .map(linea => {
        const limpia = linea.trim();
        if (!limpia) return linea;
        const tokens = limpia.split(/\s+/);
        const patronAcorde = /^[A-G](?:#|b)?(?:m|maj|min|dim|aug|sus|add)?\d*(?:\([^)]*\))?(?:\/[A-G](?:#|b)?)?$/i;
        return tokens.every(token => patronAcorde.test(token)) ? "" : linea;
      })
      .join("\n");
    const seccionesConAcordes = obtenerSeccionesEnVivo(letraOriginal);
    const seccionesSoloTexto = obtenerSeccionesEnVivo(letraSinAcordes);
    const indiceSeguro = Math.min(indiceSeccionEnVivo, Math.max(seccionesConAcordes.length, seccionesSoloTexto.length) - 1);
    const seccionConAcordes = seccionesConAcordes[indiceSeguro] || seccionesConAcordes[0];
    const seccionSoloTexto = seccionesSoloTexto[indiceSeguro] || seccionesSoloTexto[0];
    const indiceSiguiente = Number.isInteger(cuentaEntradaSeccion?.indice) ? cuentaEntradaSeccion.indice : -1;
    const seccionSiguienteConAcordes = indiceSiguiente >= 0 && indiceSiguiente !== indiceSeguro ? seccionesConAcordes[indiceSiguiente] : null;
    const seccionSiguienteSoloTexto = indiceSiguiente >= 0 && indiceSiguiente !== indiceSeguro ? seccionesSoloTexto[indiceSiguiente] : null;
    const tonoOriginal = objetoRepo.tono || cancionActual.tono || "C";
    const tonoBaseEvento = cancionActual.tono || tonoOriginal;
    const semitonosEvento = calcularSemitonosEntreTonos(tonoOriginal, tonoBaseEvento);
    const semitonosTotales = semitonosEvento + semitonosEnVivo;
    const tonoTranspuesto = transponerTono(tonoBaseEvento, semitonosEnVivo);
    const letraConAcordesOriginal = seccionConAcordes?.letra || letraOriginal;
    const letraConAcordesTranspuesta = transponerLetra(letraConAcordesOriginal, semitonosTotales);
    const letraConAcordesMusicos = modoNashvilleEnVivo
      ? convertirANashville(letraConAcordesTranspuesta, tonoTranspuesto)
      : letraConAcordesTranspuesta;
    const letraSiguienteConAcordesTranspuesta = transponerLetra(seccionSiguienteConAcordes?.letra || "", semitonosTotales);
    const letraSiguienteConAcordesMusicos = modoNashvilleEnVivo
      ? convertirANashville(letraSiguienteConAcordesTranspuesta, tonoTranspuesto)
      : letraSiguienteConAcordesTranspuesta;
    const letraSiguienteSoloTexto = seccionSiguienteSoloTexto?.letra || "";
    const diapositivasConAcordes = dividirEnDiapositivas(letraConAcordesMusicos);
    const diapositivasSoloTexto = dividirEnDiapositivas(seccionSoloTexto?.letra || letraSinAcordes);
    const totalDiapositivas = Math.max(diapositivasConAcordes.length, diapositivasSoloTexto.length);
    const indiceDiapositiva = Math.min(indiceDiapositivaEnVivo, totalDiapositivas - 1);
    const letraCompleta = modoVisualizacionProyeccion === "letras_acordes"
      ? letraConAcordesMusicos
      : (seccionSoloTexto?.letra || letraSinAcordes);
    const letraDiapositiva = modoVisualizacionProyeccion === "letras_acordes"
      ? (diapositivasConAcordes[indiceDiapositiva] || "")
      : (diapositivasSoloTexto[indiceDiapositiva] || "");

    return {
      letra: modoPresentacionProyeccion === "diapositivas" ? letraDiapositiva : letraCompleta,
      letraSoloTexto: seccionSoloTexto?.letra || letraSinAcordes,
      letraConAcordes: letraConAcordesMusicos,
      tonoOriginal,
      tonoTranspuesto,
      semitonos: semitonosEnVivo,
      modoNashville: modoNashvilleEnVivo,
      diapositivasSoloTexto,
      diapositivasConAcordes,
      indiceDiapositiva,
      totalDiapositivas,
      modoPresentacion: modoPresentacionProyeccion,
      seccion: seccionConAcordes?.titulo || seccionSoloTexto?.titulo || "",
      siguienteSeccion: cuentaEntradaSeccion && seccionSiguienteConAcordes ? {
        titulo: seccionSiguienteConAcordes.titulo || seccionSiguienteSoloTexto?.titulo || cuentaEntradaSeccion.etiqueta,
        letra: modoVisualizacionProyeccion === "letras_acordes" ? letraSiguienteConAcordesMusicos : letraSiguienteSoloTexto,
        restantes: cuentaEntradaSeccion.restantes
      } : null,
      indiceSeccion: indiceSeguro,
      totalSecciones: Math.max(seccionesConAcordes.length, seccionesSoloTexto.length),
      indiceCancion: indiceCancionEnVivo,
      modoVisualizacion: modoVisualizacionProyeccion,
      fondoPublico: {
        preset: fondoPresetPublico,
        image: fondoImagenPublico,
        darkness: fondoOscurecimientoPublico
      },
      titulo: cancionActual.titulo || objetoRepo.titulo || ""
    };
  };

  estadoProyeccionRef.current = {
    modoActivo: modoEnVivoActivo,
    payload: construirEstadoProyeccion()
  };

  const publicarEstadoProyeccion = (canal = canalProyeccionRef.current) => {
    const estadoActual = estadoProyeccionRef.current;
    if (!canal || !estadoActual.modoActivo) return;
    canal.send({
      type: "broadcast",
      event: "actualizacion",
      payload: estadoActual.payload
    });
  };

  useEffect(() => {
    if (!esModoProyeccion || Platform.OS !== "web" || typeof document === "undefined") return;
    const actualizarPantallaCompleta = () => setProyeccionEnPantallaCompleta(!!document.fullscreenElement);
    document.addEventListener("fullscreenchange", actualizarPantallaCompleta);
    actualizarPantallaCompleta();
    return () => document.removeEventListener("fullscreenchange", actualizarPantallaCompleta);
  }, [esModoProyeccion]);

  const activarPantallaCompletaProyeccion = async () => {
    if (typeof document === "undefined") return;
    const elemento = document.documentElement;
    const solicitarPantallaCompleta = elemento.requestFullscreen || elemento.webkitRequestFullscreen;
    if (!solicitarPantallaCompleta) {
      window.alert("Este navegador no permite activar pantalla completa desde SoundTeam. Usa la opción de pantalla completa del navegador.");
      return;
    }
    try {
      await solicitarPantallaCompleta.call(elemento);
    } catch (_) {
      window.alert("No se pudo activar la pantalla completa. Pulsa el botón desde esta ventana o usa la opción de pantalla completa del navegador.");
    }
  };

  useEffect(() => {
    if (!esModoProyeccion || !isSupabaseConfigured) return;

    let mounted = true;
    const canal = supabase.channel(`soundteam-proyeccion-${idProyeccionURL}`);

    canal.on("broadcast", { event: "actualizacion" }, ({ payload }) => {
      if (!mounted) return;
      const nuevoIndice = payload?.indiceCancion ?? null;
      if (nuevoIndice !== indiceCancionProyectadaRef.current) {
        indiceCancionProyectadaRef.current = nuevoIndice;
        posicionScrollProyeccionRef.current = 0;
        requestAnimationFrame(() => {
          scrollProyeccionRef.current?.scrollTo({ y: 0, animated: false });
        });
      }
      const modoLocal = modoPantallaProyeccion;
      const indiceSlide = Math.max(0, Number(payload?.indiceDiapositiva) || 0);
      const diapositivasLocal = modoLocal === "letras_acordes"
        ? payload?.diapositivasConAcordes
        : payload?.diapositivasSoloTexto;
      setDatosProyeccion(payload ? {
        ...payload,
        letra: payload.modoPresentacion === "diapositivas"
          ? (diapositivasLocal?.[indiceSlide] || "")
          : (modoLocal === "letras_acordes"
            ? (payload.letraConAcordes || payload.letra || "")
            : (payload.letraSoloTexto || payload.letra || "")),
        modoVisualizacion: modoLocal
      } : null);
    });

    canal.on("broadcast", { event: "desplazar" }, ({ payload }) => {
      if (!mounted) return;
      const delta = Number(payload?.delta) || 0;
      const nuevaPosicion = Math.max(0, posicionScrollProyeccionRef.current + delta);
      posicionScrollProyeccionRef.current = nuevaPosicion;
      scrollProyeccionRef.current?.scrollTo({ y: nuevaPosicion, animated: true });
    });

    canal.on("broadcast", { event: "inicio_letra" }, () => {
      if (!mounted) return;
      posicionScrollProyeccionRef.current = 0;
      scrollProyeccionRef.current?.scrollTo({ y: 0, animated: true });
    });

    canal.on("broadcast", { event: "cerrar" }, () => {
      if (mounted) setDatosProyeccion(null);
    });

    canal.subscribe(status => {
      if (status === "SUBSCRIBED") {
        canal.send({
          type: "broadcast",
          event: "solicitar_estado",
          payload: {}
        });
      }
    });

    return () => {
      mounted = false;
      supabase.removeChannel(canal);
    };
  }, [esModoProyeccion, idProyeccionURL]);

  useEffect(() => {
    if (!modoEnVivoActivo || !proyeccionAbierta) return;
    publicarEstadoProyeccion();
  }, [
    modoEnVivoActivo,
    proyeccionAbierta,
    setlistEnVivoActual,
    indiceCancionEnVivo,
    repertorio,
    semitonosEnVivo,
    modoNashvilleEnVivo,
    modoVisualizacionProyeccion,
    modoPresentacionProyeccion,
    indiceSeccionEnVivo,
    indiceDiapositivaEnVivo,
    cuentaEntradaSeccion,
    fondoPresetPublico,
    fondoImagenPublico,
    fondoOscurecimientoPublico
  ]);

  const cargarRepertorioSupabase = async () => {
    if (!sesionIniciada) return;
    if (!organizacionId || !actorIntegranteId) return;
    const { data, error } = await supabase.rpc("soundteam_listar_repertorio_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
    });
    if (error) {
      setErrorDatos(`No se pudo cargar el repertorio: ${error.message}`);
      return;
    }
    if (data) {
      setRepertorio(data.filter((c) => String(c.sede_id || "general").toLowerCase() === String(sedeIdSeleccionada).toLowerCase()).map((c) => ({
        id: c.id,
        titulo: normalizarTituloCancion(c.titulo),
        artista: c.artista || "Sin artista",
        tono: c.tono || "",
        bpm: c.bpm || "",
        compas: c.compas || "",
        tipoSet: (c.tipo_set || "").toLowerCase(),
        letra: c.letra || "",
        sedeId: c.sede_id,
      })));
    } else {
      setRepertorio([]);
    }
  };

  useEffect(() => {
    if (sesionIniciada) cargarRepertorioSupabase();
  }, [sedeIdSeleccionada, sesionIniciada, organizacionId, actorIntegranteId]);

  const [cancionSeleccionadaDetalle, setCancionSeleccionadaDetalle] = useState(null);

  const [modoEdicionCancion, setModoEdicionCancion] = useState(false);
  const [idCancionEditando, setIdCancionEditando] = useState(null);
  const [nuevoTituloCancion, setNuevoTituloCancion] = useState("");
  const [nuevoArtistaCancion, setNuevoArtistaCancion] = useState("");
  const [nuevoTonoCancion, setNuevoTonoCancion] = useState("");
  const [nuevoBpmCancion, setNuevoBpmCancion] = useState("");
  const [nuevoCompasCancion, setNuevoCompasCancion] = useState("");
  const [nuevoTipoSetCancion, setNuevoTipoSetCancion] = useState("");
  const [nuevaLetraCancion, setNuevaLetraCancion] = useState("");
  const [etiquetasActuales, setEtiquetasActuales] = useState([]);
  const [mostrarFormularioCancion, setMostrarFormularioCancion] = useState(false);
  const [mostrarBibliotecaMusical, setMostrarBibliotecaMusical] = useState(true);
  const [seccionCancionActiva, setSeccionCancionActiva] = useState(0);
  const [seccionesEditorCancion, setSeccionesEditorCancion] = useState([{ id: 1, titulo: "ESTROFA 1", letra: "" }]);
  const scrollLetraRef = useRef(null);
  const posicionesSeccionesRef = useRef({});
  const siguienteIdSeccion = useRef(2);
  const estadoInicialFormularioCancion = useRef(null);

  const obtenerEstadoFormularioCancion = () => JSON.stringify([
    nuevoTituloCancion, nuevoArtistaCancion, nuevoTonoCancion, nuevoBpmCancion,
    nuevoCompasCancion, nuevoTipoSetCancion, etiquetasActuales, seccionesEditorCancion
  ]);

  useEffect(() => {
    if (mostrarFormularioCancion) {
      estadoInicialFormularioCancion.current = obtenerEstadoFormularioCancion();
    } else {
      estadoInicialFormularioCancion.current = null;
    }
  }, [mostrarFormularioCancion]);

  const cancelarFormularioCancion = () => {
    const hayCambios = estadoInicialFormularioCancion.current !== null
      && obtenerEstadoFormularioCancion() !== estadoInicialFormularioCancion.current;
    if (hayCambios && !confirm("Hay cambios sin guardar. ¿Deseas descartarlos?")) return;

    setModoEdicionCancion(false);
    setIdCancionEditando(null);
    setMostrarFormularioCancion(false);
    setNuevoTituloCancion("");
    setNuevoArtistaCancion("");
    setNuevoTonoCancion("");
    setNuevoBpmCancion("");
    setNuevoCompasCancion("");
    setNuevoTipoSetCancion("");
    setNuevaLetraCancion("");
    setEtiquetasActuales([]);
    setSeccionesEditorCancion([{ id: siguienteIdSeccion.current++, titulo: "ESTROFA 1", letra: "" }]);
    setMostrarBibliotecaMusical(true);
    setCancionSeleccionadaDetalle(null);
  };

  const [idServicioChatActivo, setIdServicioChatActivo] = useState(null);
  const [mostrarDetalleChatMovil, setMostrarDetalleChatMovil] = useState(false);
  const [mensajesChat, setMensajesChat] = useState([]);
  const [nuevoMensajeTexto, setNuevoMensajeTexto] = useState("");
  const [idMensajeEditando, setIdMensajeEditando] = useState(null);

  const cargarMensajesSupabase = async () => {
    if (!sesionIniciada || idServicioChatActivo === null) {
      setMensajesChat([]);
      return;
    }
    if (!organizacionId || !actorIntegranteId) return;
    const { data, error } = await supabase.rpc("soundteam_listar_mensajes_servicio_v2", {
      p_organizacion_id: organizacionId,
      p_servicio_id: idServicioChatActivo,
      p_actor_integrante_id: actorIntegranteId,
    });
    if (error) {
      setErrorDatos(`No se pudieron cargar los mensajes: ${error.message}`);
      return;
    }
    setMensajesChat(data || []);
  };

  useEffect(() => {
    if (sesionIniciada && pestana === "chat") cargarMensajesSupabase();
  }, [idServicioChatActivo, sesionIniciada, pestana, organizacionId, actorIntegranteId]);

  const aceptarInvitacion = async () => {
    const token = tokenInvitacionInput.trim();
    if (!/^[0-9a-fA-F]{64}$/.test(token)) {
      setErrorAuth("El token de invitación debe tener 64 caracteres hexadecimales.");
      return;
    }
    setCargandoAuth(true);
    setErrorAuth("");
    try {
      const { error: errorAceptacion } = await supabase.rpc("soundteam_aceptar_invitacion_v2", { p_token: token });
      if (errorAceptacion) throw errorAceptacion;
      const { data: perfiles, error: errorPerfiles } = await supabase.rpc("soundteam_listar_mis_perfiles_v2");
      if (errorPerfiles) throw errorPerfiles;
      if (!Array.isArray(perfiles) || perfiles.length === 0) throw new Error("La invitación fue aceptada, pero no se encontró el perfil activo.");
      setPerfilesDisponibles(perfiles);
      setSesionAuthSinPerfil(false);
      setTokenInvitacionInput("");
      setMensajeAuth("Invitación aceptada. Selecciona la organización y el perfil para continuar.");
    } catch (error) {
      setErrorAuth(`No se pudo aceptar la invitación: ${error.message}`);
    } finally {
      setCargandoAuth(false);
    }
  };

  const handleLogin = async () => {
    const email = emailInput.trim().toLowerCase();
    if (!email || !passwordInput) {
      setErrorAuth("Ingresa tu correo electrónico y contraseña.");
      return;
    }
    if (!isSupabaseConfigured) {
      setErrorAuth("Supabase no está configurado. Revisa las variables de entorno.");
      return;
    }

    setCargandoAuth(true);
    setErrorAuth("");
    try {
      const { error } = await supabase.auth.signInWithPassword({ email, password: passwordInput });
      if (error) setErrorAuth(`No se pudo iniciar sesión: ${error.message}`);
    } catch (error) {
      setErrorAuth(`Error inesperado al iniciar sesión: ${error.message}`);
    } finally {
      setCargandoAuth(false);
    }
  };

  const handleRegistro = async () => {
    const email = emailInput.trim().toLowerCase();
    if (!email || !passwordInput) {
      setErrorAuth("Ingresa el correo y la contraseña para crear tu cuenta.");
      return;
    }
    if (passwordInput.length < 12 || passwordInput.length > 128 ||
        !/[a-z]/.test(passwordInput) || !/[A-Z]/.test(passwordInput) ||
        !/[0-9]/.test(passwordInput) || !/[^A-Za-z0-9]/.test(passwordInput)) {
      setErrorAuth("Usa una contraseña de 12 a 128 caracteres con mayúsculas, minúsculas, números y símbolos.");
      return;
    }
    setCargandoAuth(true);
    setErrorAuth("");
    setMensajeAuth("");
    try {
      const redirectTo = typeof window !== "undefined" ? `${window.location.origin}/` : undefined;
      const { data, error } = await supabase.auth.signUp({
        email,
        password: passwordInput,
        options: { emailRedirectTo: redirectTo },
      });
      if (error) throw error;
      if (data?.session) {
        await verificarSesionActiva(data.session);
      } else {
        setModoRegistro(false);
        setPasswordInput("");
        setMensajeAuth("Cuenta creada. Confirma tu correo desde el mensaje que te enviamos. Después inicia sesión y pega el token de invitación.");
      }
    } catch (error) {
      setErrorAuth(`No se pudo crear la cuenta: ${error.message}`);
    } finally {
      setCargandoAuth(false);
    }
  };

  const handleRecuperarPassword = async () => {
    const email = emailInput.trim().toLowerCase();
    if (!email) {
      setErrorAuth("Escribe tu correo electrónico para enviarte el enlace.");
      return;
    }
    setCargandoAuth(true);
    setErrorAuth("");
    setMensajeAuth("");
    try {
      const redirectTo = typeof window !== "undefined" ? `${window.location.origin}/` : undefined;
      const { error } = await supabase.auth.resetPasswordForEmail(email, { redirectTo });
      if (error) setErrorAuth(`No se pudo enviar el enlace: ${error.message}`);
      else setMensajeAuth("Si el correo está registrado, recibirás un enlace. Revisa también la carpeta de spam.");
    } catch (error) {
      setErrorAuth(`Error al recuperar la contraseña: ${error.message}`);
    } finally {
      setCargandoAuth(false);
    }
  };

  const handleActualizarPassword = async () => {
    if (nuevaPassword.length < 12 || nuevaPassword.length > 128 ||
        !/[a-z]/.test(nuevaPassword) || !/[A-Z]/.test(nuevaPassword) ||
        !/[0-9]/.test(nuevaPassword) || !/[^A-Za-z0-9]/.test(nuevaPassword)) {
      setErrorAuth("Usa una contraseña de 12 a 128 caracteres con mayúsculas, minúsculas, números y símbolos.");
      return;
    }
    if (nuevaPassword !== confirmarNuevaPassword) {
      setErrorAuth("Las contraseñas no coinciden.");
      return;
    }
    setCargandoAuth(true);
    setErrorAuth("");
    setMensajeAuth("");
    try {
      if (cambioPasswordTemporal) {
        const { error } = await supabase.functions.invoke("soundteam-password-admin", {
          body: { action: "complete", newPassword: nuevaPassword }
        });
        if (error) {
          setErrorAuth(`No se pudo cambiar la contraseña temporal: ${error.message}`);
          return;
        }
      } else {
        const { error } = await supabase.auth.updateUser({ password: nuevaPassword });
        if (error) {
          setErrorAuth(`No se pudo actualizar la contraseña: ${error.message}`);
          return;
        }
      }
      await supabase.auth.signOut();
      setModoRecuperacionPassword(false);
      setCambioPasswordTemporal(false);
      setNuevaPassword("");
      setConfirmarNuevaPassword("");
      setPasswordInput("");
      setMensajeAuth("Contraseña actualizada. Ya puedes iniciar sesión.");
    } catch (error) {
      setErrorAuth(`Error al actualizar la contraseña: ${error.message}`);
    } finally {
      setCargandoAuth(false);
    }
  };

  useEffect(() => {
    const tauri = typeof window !== "undefined" ? window.__TAURI__ : null;
    // Desktop OAuth uses the registered soundteam:// callback through Tauri deep links.
    const esTauri = Boolean(tauri?.deepLink);
    if (Platform.OS === "web" && !esTauri) return;
    let activo = true;
    let liberarDeepLink = null;
    const procesarRetornoGoogle = async (url) => {
      if (!url || !activo) return;
      try {
        const recibido = new URL(url);
        if (recibido.protocol !== "soundteam:") return;
        const errorOAuth = recibido.searchParams.get("error_description") || recibido.searchParams.get("error");
        if (errorOAuth) {
          setErrorAuth(`Google no autorizó el acceso: ${errorOAuth}`);
          return;
        }
        const code = recibido.searchParams.get("code");
        if (code) {
          setCargandoAuth(true);
          const { error } = await supabase.auth.exchangeCodeForSession(code);
          if (error) setErrorAuth(`No se pudo completar el inicio de sesión: ${error.message}`);
        }
      } catch (error) {
        setErrorAuth(`No se pudo procesar el retorno de Google: ${error.message}`);
      } finally {
        if (activo) setCargandoAuth(false);
      }
    };
    if (esTauri) {
      tauri.deepLink.getCurrent().then((urls) => {
        if (Array.isArray(urls)) urls.forEach(procesarRetornoGoogle);
      }).catch(() => {});
      tauri.deepLink.onOpenUrl((urls) => {
        if (Array.isArray(urls)) urls.forEach(procesarRetornoGoogle);
      }).then((unlisten) => {
        if (activo) liberarDeepLink = unlisten;
        else unlisten();
      }).catch((error) => {
        if (activo) setErrorAuth(`No se pudo activar el retorno de Google: ${error.message}`);
      });
      return () => {
        activo = false;
        if (liberarDeepLink) liberarDeepLink();
      };
    }
    const subscription = Linking.addEventListener("url", ({ url }) => procesarRetornoGoogle(url));
    Linking.getInitialURL().then(procesarRetornoGoogle).catch(() => {});
    return () => { activo = false; subscription.remove(); };
  }, []);

  const handleGoogleLogin = async () => {
    if (!isSupabaseConfigured) {
      setErrorAuth("Supabase no está configurado.");
      return;
    }
    if (googleLoginEnCursoRef.current) return;
    googleLoginEnCursoRef.current = true;
    setCargandoAuth(true);
    setErrorAuth("");
    try {
      const esWeb = Platform.OS === "web";
      const tauri = esWeb && typeof window !== "undefined" ? window.__TAURI__ : null;
      const esTauri = Boolean(tauri?.opener && tauri?.deepLink);
      const redirectTo = esTauri
        ? "https://soundteam-git-feat-instalables-multiplataforma-sound-team.vercel.app/auth-callback.html"
        : esWeb
          ? (typeof window !== "undefined" && window.location ? `${window.location.origin}/` : undefined)
          : "soundteam://auth/callback";
      const { data, error } = await supabase.auth.signInWithOAuth({
        provider: "google",
        options: {
          redirectTo,
          skipBrowserRedirect: !esWeb || esTauri,
          queryParams: { prompt: "select_account" }
        }
      });
      if (error) throw error;
      if (esTauri) {
        if (!data?.url) throw new Error("Supabase no devolvió la dirección de autenticación.");
        await tauri.opener.openUrl(data.url);
      } else if (!esWeb) {
        if (!data?.url) throw new Error("Supabase no devolvió la dirección de autenticación.");
        await Linking.openURL(data.url);
      }
    } catch (error) {
      setErrorAuth(`Error al conectar con Google: ${error.message}`);
    } finally {
      googleLoginEnCursoRef.current = false;
      setCargandoAuth(false);
    }
  };

  const handleLogout = async () => {
    if (Platform.OS === "web" && typeof localStorage !== "undefined" && usuarioId) {
      try { localStorage.removeItem(`soundteam:selected-profile:${usuarioId}`); } catch (_) {}
    }
    if (canalProyeccionRef.current) { try { await cerrarProyeccion(); } catch (_) {} }
    const { error } = await supabase.auth.signOut();
    if (error) {
      setErrorAuth(`No se pudo cerrar la sesión: ${error.message}`);
      return;
    }
    setSesionIniciada(false);
    setUsuario("");
    setUsuarioId(null);
    setPerfilActivo(null);
    setOrganizacionId(null);
    setActorIntegranteId(null);
    setPerfilesDisponibles([]);
    setSesionAuthSinPerfil(false);
    setTokenInvitacionInput("");
    setModoRegistro(false);
    setIntegrantes([]);
    setServicios([]);
    setServiciosChatFuente([]);
    setRepertorio([]);
    setMensajesChat([]);
    setIdServicioChatActivo(null);
    setFotoPerfil(null);
    setFotoPerfilRuta(null);
    setEmailInput("");
    setPasswordInput("");
    setRolUsuario("miembro");
    setRolesMusicalesUsuario([]);
    setPestana("inicio");
    setErrorAuth("");
    setErrorDatos("");
  };

  const guardarPerfilPersonal = async (nuevoNombre = nombrePerfilInput, nuevaFoto = fotoPerfilRuta) => {
    if (!usuarioId) return false;
    const nombreLimpio = String(nuevoNombre || "").trim();
    if (!nombreLimpio) { alert("Escribe tu nombre."); return false; }
    setGuardandoPerfil(true);
    let fotoVisible = null;
    if (nuevaFoto) {
      const { data: avatarFirmado, error: avatarError } = await supabase.storage.from("avatars").createSignedUrl(nuevaFoto, 3600);
      if (avatarError) { setGuardandoPerfil(false); alert(`No se pudo preparar la foto privada: ${avatarError.message}`); return false; }
      fotoVisible = avatarFirmado?.signedUrl || null;
    }
    if (!organizacionId || !actorIntegranteId) {
      setGuardandoPerfil(false);
      alert("No hay una organización y perfil activos.");
      return false;
    }
    const { error } = await supabase.rpc("soundteam_actualizar_perfil_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
      p_nombre: nombreLimpio,
      p_avatar_url: nuevaFoto || null,
    });
    setGuardandoPerfil(false);
    if (error) { alert(`No se pudo guardar tu perfil: ${error.message}`); return false; }
    setUsuario(nombreLimpio);
    setNombrePerfilInput(nombreLimpio);
    setFotoPerfilRuta(nuevaFoto || null);
    setFotoPerfil(fotoVisible);
    alert("Perfil actualizado.");
    return true;
  };

  const seleccionarFotoPerfil = async () => {
    const permiso = await ImagePicker.requestMediaLibraryPermissionsAsync();
    if (!permiso.granted) { alert("Necesitamos permiso para acceder a tus fotos."); return; }
    const resultado = await ImagePicker.launchImageLibraryAsync({ mediaTypes: ["images"], allowsEditing: true, aspect: [1, 1], quality: 0.82 });
    if (resultado.canceled || !resultado.assets?.[0]) return;
    const asset = resultado.assets[0];
    try {
      setGuardandoPerfil(true);
      const extension = (asset.fileName || asset.uri.split(".").pop() || "jpg").split(".").pop().toLowerCase();
      if (!organizacionId || !actorIntegranteId) throw new Error("No hay un perfil activo para guardar la foto.");
      const ruta = `${usuarioId}/${organizacionId}/${actorIntegranteId}/avatar-${Date.now()}.${extension}`;
      const respuesta = await fetch(asset.uri);
      const archivo = await respuesta.blob();
      const { error: uploadError } = await supabase.storage.from("avatars").upload(ruta, archivo, { upsert: true, contentType: asset.mimeType || "image/jpeg" });
      if (uploadError) throw uploadError;
      const guardado = await guardarPerfilPersonal(nombrePerfilInput, ruta);
      if (!guardado) setGuardandoPerfil(false);
    } catch (error) {
      setGuardandoPerfil(false);
      alert(`No se pudo cargar la foto: ${error.message}`);
    }
  };

  const quitarFotoPerfil = async () => {
    await guardarPerfilPersonal(nombrePerfilInput, null);
  };

  const activarPerfilSeleccionado = async (perfil) => {
    if (!perfil?.organizacion_id || !perfil?.integrante_id) return;
    setErrorAuth("");
    if (Platform.OS === "web" && typeof localStorage !== "undefined" && usuarioId) {
      try {
        localStorage.setItem(`soundteam:selected-profile:${usuarioId}`, JSON.stringify({
          organizacion_id: perfil.organizacion_id,
          integrante_id: perfil.integrante_id,
        }));
      } catch (_) {}
    }
    setPerfilActivo(perfil);
    setOrganizacionId(perfil.organizacion_id);
    setActorIntegranteId(perfil.integrante_id);
    setUsuario(perfil.perfil_nombre || "Integrante");
    setNombrePerfilInput(perfil.perfil_nombre || "");
    setRolUsuario(String(perfil.rol_organizacion || "miembro").toLowerCase());
    setRolesMusicalesUsuario(Array.isArray(perfil.roles_musicales) ? perfil.roles_musicales : []);
    setSedeIdSeleccionada(perfil.sede_id || "general");
    setFotoPerfil(null);
    setFotoPerfilRuta(null);
    const { data: rutaAvatar, error: errorAvatar } = await supabase.rpc("soundteam_obtener_avatar_perfil_v2", {
      p_organizacion_id: perfil.organizacion_id,
      p_actor_integrante_id: perfil.integrante_id,
    });
    if (!errorAvatar && rutaAvatar) {
      setFotoPerfilRuta(rutaAvatar);
      const { data: avatarFirmado } = await supabase.storage.from("avatars").createSignedUrl(rutaAvatar, 3600);
      setFotoPerfil(avatarFirmado?.signedUrl || null);
    }
    setSesionIniciada(true);
    setPerfilesDisponibles([]);
    setIntegrantes([]);
    setServicios([]);
    setServiciosChatFuente([]);
    setRepertorio([]);
    setMensajesChat([]);
    setIdServicioChatActivo(null);
    await sincronizarDatosApp(String(perfil.rol_organizacion || "miembro").toLowerCase());
  };

  const volverASeleccionPerfiles = async () => {
    if (Platform.OS === "web" && typeof localStorage !== "undefined" && usuarioId) {
      try { localStorage.removeItem(`soundteam:selected-profile:${usuarioId}`); } catch (_) {}
    }
    if (canalProyeccionRef.current) await cerrarProyeccion();
    const { data, error } = await supabase.rpc("soundteam_listar_mis_perfiles_v2");
    if (error) {
      alert(`No se pudieron consultar tus perfiles: ${error.message}`);
      return;
    }
    setSesionIniciada(false);
    setPerfilesDisponibles(data || []);
    setSesionAuthSinPerfil(!Array.isArray(data) || data.length === 0);
    setMensajeAuth(!Array.isArray(data) || data.length === 0
      ? "Tu cuenta no tiene perfiles activos. Si recibiste una invitación, pega aquí el token para vincularte."
      : "");
    setPerfilActivo(null);
    setOrganizacionId(null);
    setActorIntegranteId(null);
    setIntegrantes([]);
    setServicios([]);
    setServiciosChatFuente([]);
    setRepertorio([]);
    setMensajesChat([]);
    setIdServicioChatActivo(null);
  };

  const crearOrganizacion = async () => {
    const nombre = nombreNuevaOrganizacion.trim();
    if (!nombre) { alert("Escribe el nombre de la iglesia u organización."); return; }
    if (nombre.length > 120) { alert("El nombre no puede superar los 120 caracteres."); return; }
    if (rolUsuario !== "propietario") { alert("Solo el propietario de SoundTeam puede crear organizaciones."); return; }
    setCreandoOrganizacion(true);
    const { error } = await supabase.rpc("soundteam_crear_organizacion_v1", {
      p_nombre: nombre,
      p_nombre_propietario: usuario || emailUsuario || "Propietario",
    });
    setCreandoOrganizacion(false);
    if (error) { alert("No se pudo crear la organización: " + error.message); return; }
    setNombreNuevaOrganizacion("");
    await volverASeleccionPerfiles();
    alert("La organización \"" + nombre + "\" fue creada. Ahora selecciona su perfil para ingresar.");
  };

  const recargarDatosApp = async () => {
    setErrorDatos("");
    await Promise.all([
      sincronizarDatosApp(),
      cargarServiciosSupabase(),
      cargarServiciosChatSupabase(),
      cargarRepertorioSupabase(),
      cargarMensajesSupabase(),
    ]);
  };

  // Recuperar datos al volver a esta pestaña del navegador.
  // La pestaña puede quedar suspendida en segundo plano y perder sincronía
  // aunque la sesión y los datos de Supabase sigan intactos.
  useEffect(() => {
    if (Platform.OS !== "web" || typeof document === "undefined") return;
    let ultimaRecarga = 0;
    let enRecarga = false;
    const recuperarAlVolver = () => {
      if (document.visibilityState !== "visible" || !sesionIniciada || !organizacionId || !actorIntegranteId) return;
      const ahora = Date.now();
      if (enRecarga || ahora - ultimaRecarga < 2500) return;
      ultimaRecarga = ahora;
      enRecarga = true;
      Promise.resolve(recargarDatosApp()).finally(() => { enRecarga = false; });
    };
    document.addEventListener("visibilitychange", recuperarAlVolver);
    window.addEventListener("focus", recuperarAlVolver);
    return () => {
      document.removeEventListener("visibilitychange", recuperarAlVolver);
      window.removeEventListener("focus", recuperarAlVolver);
    };
  }, [sesionIniciada, organizacionId, actorIntegranteId, sedeIdSeleccionada]);

  const esAdmin = rolUsuario === "propietario" || rolUsuario === "admin";
  const esAdminOLider = esAdmin || rolUsuario === "admin_sede" || rolUsuario === "lider";

  const generarInvitacionIntegrante = async (integrante) => {
    if (!organizacionId || !actorIntegranteId || !integrante?.id || !integrante?.email) {
      alert("El perfil debe tener un correo válido antes de generar la invitación.");
      return;
    }
    const { data, error } = await supabase.rpc("soundteam_crear_invitacion_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
      p_integrante_id: integrante.id,
      p_email: integrante.email,
    });
    if (error) {
      alert(`No se pudo generar la invitación: ${error.message}`);
      return;
    }
    const token = Array.isArray(data) ? data[0]?.token : null;
    if (!token) {
      alert("El servidor no devolvió el token de invitación.");
      return;
    }
    alert(`Invitación para ${integrante.nombre}. Compártela directamente con esa persona; vence en 72 horas:\n\n${token}\n\nDebe crear o usar una cuenta Auth con este mismo correo y aceptar el token en SoundTeam.`);
  };

  const revocarInvitacionIntegrante = async (integrante) => {
    if (!organizacionId || !actorIntegranteId || !integrante?.id) return;
    if (!confirm(`¿Revocar la invitación pendiente de ${integrante.nombre}?`)) return;
    const { data, error } = await supabase.rpc("soundteam_revocar_invitacion_perfil_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
      p_integrante_id: integrante.id,
    });
    if (error) {
      alert(`No se pudo revocar la invitación: ${error.message}`);
      return;
    }
    alert(data ? "Invitación revocada." : "Este perfil no tiene una invitación pendiente.");
  };

  const eliminarServicio = async (servicio) => {
    if (!organizacionId || !actorIntegranteId || !servicio?.id || !esAdminOLider) return;
    const confirmado = confirm(
      `¿Eliminar definitivamente "${servicio.titulo || "Servicio"}" del ${servicio.fecha}? Se borrarán también sus asignaciones, notificaciones y mensajes del chat. Esta acción no se puede deshacer.`
    );
    if (!confirmado) return;
    const { error } = await supabase.rpc("soundteam_eliminar_servicio_v1", {
      p_servicio_id: Number(servicio.id),
      p_actor_integrante_id: actorIntegranteId,
    });
    if (error) {
      alert(`No se pudo eliminar el evento: ${error.message}`);
      return;
    }
    if (String(idServicioChatActivo) === String(servicio.id)) {
      setIdServicioChatActivo(null);
      setMensajesChat([]);
    }
    await Promise.all([cargarServiciosSupabase(), cargarServiciosChatSupabase()]);
    alert("Evento eliminado definitivamente.");
  };

  const cargarAuditoria = async (sedeFiltro = filtroAuditoriaSede) => {
    if (!organizacionId || !actorIntegranteId) return;
    setCargandoAuditoria(true);
    setErrorAuditoria("");
    const { data, error } = await supabase.rpc("soundteam_listar_auditoria_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
      p_sede_id: sedeFiltro || null,
      p_limite: 100,
    });
    if (error) {
      setErrorAuditoria(error.message || "No se pudo cargar la auditoría.");
      setAuditoriaItems([]);
    } else {
      setAuditoriaItems(data || []);
    }
    setCargandoAuditoria(false);
  };

  const suspenderIntegrante = async (integrante) => {
    if (!organizacionId || !actorIntegranteId || !integrante?.id) return;
    if (!confirm(`¿Suspender a ${integrante.nombre} en esta organización? Se conservarán sus asignaciones e historial, pero perderá el acceso a este espacio.`)) return;
    const { error } = await supabase.rpc("soundteam_suspender_integrante_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
      p_objetivo_integrante_id: integrante.id,
    });
    if (error) {
      alert(`No se pudo suspender el integrante: ${error.message}`);
      return;
    }
    await sincronizarDatosApp();
    alert("Integrante suspendido. Su historial y asignaciones se conservaron.");
  };

  const reactivarIntegrante = async (integrante) => {
    if (!organizacionId || !actorIntegranteId || !integrante?.id) return;
    if (!confirm(`¿Reactivar a ${integrante.nombre}? Recuperará el acceso a esta organización.`)) return;
    const { error } = await supabase.rpc("soundteam_reactivar_integrante_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
      p_objetivo_integrante_id: integrante.id,
    });
    if (error) {
      alert(`No se pudo reactivar el integrante: ${error.message}`);
      return;
    }
    await sincronizarDatosApp();
    alert("Integrante reactivado. Ya puede volver a acceder.");
  };

  const retirarIntegrante = async (integrante) => {
    if (!organizacionId || !actorIntegranteId || !integrante?.id) return;
    const esRetiroGlobal = rolUsuario === "propietario" || rolUsuario === "admin";
    const accion = esRetiroGlobal ? "eliminar definitivamente de la organización" : "retirar de tu sede";
    if (!confirm(`¿${accion.charAt(0).toUpperCase() + accion.slice(1)} a ${integrante.nombre}? Perderá el acceso, pero se conservarán su historial y participaciones. Esta acción quedará registrada.`)) return;
    const { error } = await supabase.rpc("soundteam_retirar_integrante_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
      p_objetivo_integrante_id: integrante.id,
    });
    if (error) {
      alert(`No se pudo retirar el integrante: ${error.message}`);
      return;
    }
    await sincronizarDatosApp();
    alert("Integrante retirado. Su acceso fue revocado y su historial se conservó.");
  };

  const generarClaveTemporal = async (integrante) => {
    if (!esAdminOLider) return;
    if (integrante?.tieneCuenta !== true) {
      alert("Este integrante todavía no ha aceptado su invitación y vinculado su cuenta.");
      return;
    }
    if (!confirm(`¿Generar una nueva contraseña temporal para ${integrante.nombre}? La contraseña actual dejará de funcionar.`)) return;
    setGenerandoClaveTemporalId(integrante.id);
    try {
      const { data, error } = await supabase.functions.invoke("soundteam-password-admin", {
        body: {
          action: "reset",
          memberId: integrante.id,
          organizationId: organizacionId,
          actorProfileId: actorIntegranteId,
        }
      });
      if (error) throw error;
      if (!data?.temporaryPassword) throw new Error("El servidor no devolvió la contraseña temporal.");
      alert(`Contraseña temporal para ${integrante.nombre}:\n\n${data.temporaryPassword}\n\nVálida hasta: ${new Date(data.expiresAt).toLocaleString()}\n\nEntrégala directamente al integrante. Si tenía una sesión abierta, debe cerrarla e ingresar de nuevo. Al ingresar deberá crear su propia contraseña.`);
    } catch (error) {
      alert(`No se pudo generar la contraseña temporal: ${error.message}`);
    } finally {
      setGenerandoClaveTemporalId(null);
    }
  };
  const servicioIncluyeUsuario = (serv) => {
    const voces = serv?.voces || {};
    const instrumentos = serv?.instrumentos || {};
    const nombreNormalizado = String(usuario || "").trim().toLowerCase();
    const nombreUnicoEnSede = integrantes.filter(m =>
      m.estadoMembresia === "activo" && m.sedeId === serv.sedeId &&
      String(m.nombre || "").trim().toLowerCase() === nombreNormalizado
    ).length === 1;
    const esPrincipalPorId = !!usuarioId && String(voces.principal_user_id || "") === String(usuarioId);
    const esPrincipalLegacy = !voces.principal_user_id && nombreUnicoEnSede &&
      String(voces.principal || "").trim() === usuario;
    const esCoro = nombreUnicoEnSede &&
      String(voces.coros || "").split(",").map(n => n.trim()).includes(usuario);
    const esInstrumentista = nombreUnicoEnSede &&
      ["piano", "guitarra", "bajo", "bateria"].some(rol => String(instrumentos[rol] || "").trim() === usuario);
    return esPrincipalPorId || esPrincipalLegacy || esCoro || esInstrumentista;
  };
  const serviciosChatDisponibles = serviciosChatFuente
    .filter(serv => esAdminOLider || servicioIncluyeUsuario(serv))
    .sort((a, b) => String(b.fecha || "").localeCompare(String(a.fecha || "")));
  const servicioChatActual = serviciosChatDisponibles.find(
    serv => String(serv.id) === String(idServicioChatActivo)
  ) || null;

  useEffect(() => {
    if (serviciosChatDisponibles.length === 0) {
      setIdServicioChatActivo(null);
      setMensajesChat([]);
      return;
    }
    if (!serviciosChatDisponibles.some(serv => String(serv.id) === String(idServicioChatActivo))) {
      setIdServicioChatActivo(serviciosChatDisponibles[0].id);
    }
  }, [serviciosChatFuente, usuario, usuarioId, esAdminOLider]);
  const esVozPrincipalDeServicio = (serv) =>
    !!usuarioId &&
    String(serv?.voces?.principal_user_id || "") === String(usuarioId);

  const servicioEditandoActual = servicios.find(
    (s) => String(s.id) === String(idServicioEditando)
  );
  const esVozPrincipalEditando =
    !!servicioEditandoActual &&
    esVozPrincipalDeServicio(servicioEditandoActual) &&
    !esAdminOLider;
  const tieneInstrumentoAsignado = rolesMusicalesUsuario.some(r => ["piano", "guitarra", "bajo", "bateria"].includes(String(r).toLowerCase()));
  const esInstrumentistaEditando =
    !!servicioEditandoActual &&
    !esAdminOLider &&
    String(servicioEditandoActual.sedeId || "") === String(sedeIdSeleccionada || "") &&
    tieneInstrumentoAsignado;
  const puedeEditarOrganizacionEditando = esAdminOLider || esVozPrincipalEditando || esInstrumentistaEditando;
  const puedeEditarServicioMusical = (serv) =>
    esAdminOLider ||
    (!!serv &&
      String(serv.sedeId || "") === String(sedeIdSeleccionada || "") &&
      (esVozPrincipalDeServicio(serv) || tieneInstrumentoAsignado));
  const tienePermisoMusicalEditando = esVozPrincipalEditando || esInstrumentistaEditando;
  const puedeGestionarRepertorio = esAdmin || rolUsuario === "lider";
  const puedeAgregarCancion = puedeGestionarRepertorio || tieneInstrumentoAsignado;

  const importarCancionesCongregacionales = async () => {
    if (!puedeGestionarRepertorio || importandoCancionesCongregacionales) return;
    const confirmado = confirm(
      `Se preparó un lote de 30 canciones congregacionales para ${sedeActual.nombre}.\\n\\nSe omitirán las que ya existan en cualquier sede de esta organización, aunque tengan diferencias de mayúsculas, tildes o espacios. Los tonos y BPM son valores iniciales sugeridos y podrás editarlos. Las letras quedarán vacías para que agregues material propio o autorizado.\\n\\n¿Continuar?`
    );
    if (!confirmado) return;

    setImportandoCancionesCongregacionales(true);
    try {
      if (!organizacionId || !actorIntegranteId) throw new Error("No hay una organización y perfil activos.");
      const pendientes = CANCIONES_CONGREGACIONALES_INICIALES.map(c => ({
        titulo: normalizarTituloCancion(c.titulo),
        artista: c.artista || "Sin artista",
        tono: c.tono || "",
        bpm: String(c.bpm || "120"),
        compas: c.compas || "",
        tipo_set: c.tipo_set || c.tipoSet || "lenta",
        etiquetas: ["Congregacional", "Tono y BPM sugeridos"],
        letra: "",
      }));
      const { data: insertadas, error: errorInsercion } = await supabase.rpc("soundteam_importar_repertorio_v2", {
        p_organizacion_id: organizacionId,
        p_actor_integrante_id: actorIntegranteId,
        p_canciones: pendientes,
      });
      if (errorInsercion) throw errorInsercion;
      await cargarRepertorioSupabase();
      alert(`Importación completada. Se agregaron ${Number(insertadas || 0)} canciones nuevas. Los duplicados fueron omitidos por el servidor. Revisa y ajusta tonos y BPM según la versión de tu congregación.`);
    } catch (error) {
      alert(`Ocurrió un error durante la importación: ${error.message}`);
    } finally {
      setImportandoCancionesCongregacionales(false);
    }
  };


  const enviarOActualizarMensajeChat = async () => {
    if (idServicioChatActivo === null || !nuevoMensajeTexto.trim()) return;
    if (!organizacionId || !actorIntegranteId) {
      alert("Selecciona un perfil activo antes de usar el chat.");
      return;
    }
    if (idMensajeEditando !== null) {
      const { error } = await supabase.rpc("soundteam_editar_mensaje_servicio_v2", {
        p_organizacion_id: organizacionId,
        p_servicio_id: idServicioChatActivo,
        p_actor_integrante_id: actorIntegranteId,
        p_mensaje_id: Number(idMensajeEditando),
        p_texto: nuevoMensajeTexto.trim(),
      });
      if (error) { alert(`No se pudo corregir el mensaje: ${error.message}`); return; }
      setIdMensajeEditando(null);
    } else {
      const { error } = await supabase.rpc("soundteam_enviar_mensaje_servicio_v2", {
        p_organizacion_id: organizacionId,
        p_servicio_id: idServicioChatActivo,
        p_actor_integrante_id: actorIntegranteId,
        p_texto: nuevoMensajeTexto.trim(),
      });
      if (error) { alert(`No se pudo enviar el mensaje: ${error.message}`); return; }
    }
    setNuevoMensajeTexto("");
    await cargarMensajesSupabase();
  };

  const limpiarHistorialChat = async () => {
    if (!esAdminOLider || idServicioChatActivo === null) {
      alert("Solo Administradores y Líderes pueden limpiar el chat de un servicio.");
      return;
    }
    const servicio = servicioChatActual;
    if (!servicio) {
      alert("No se pudo identificar el servicio de este chat. Actualiza la página e inténtalo de nuevo.");
      return;
    }
    if (!confirm(`¿Borrar todos los mensajes del chat de "${servicio.titulo || "Servicio"}" del ${servicio.fecha}? Esta acción no se puede deshacer.`)) return;
    const { data, error } = await supabase.rpc("soundteam_limpiar_chat_servicio_v2", {
      p_organizacion_id: organizacionId,
      p_servicio_id: idServicioChatActivo,
      p_actor_integrante_id: actorIntegranteId,
    });
    if (error) {
      alert(`No se pudo limpiar el chat: ${error.message}`);
      return;
    }
    setMensajesChat([]);
    alert(`Historial limpiado. Mensajes retirados: ${Number(data || 0)}.`);
  };


  const guardarOActualizarCancion = async () => {
    if (!puedeAgregarCancion || (modoEdicionCancion && !esAdminOLider)) {
      alert("Puedes agregar canciones si tienes un instrumento asignado. La edición está reservada a administradores y líderes.");
      return;
    }
    if (!nuevoTituloCancion.trim()) {
      alert("Completa el título de la canción.");
      return;
    }

    const cancion = {
      titulo: normalizarTituloCancion(nuevoTituloCancion),
      artista: nuevoArtistaCancion.trim() || "Sin artista",
      tono: nuevoTonoCancion.trim() || null,
      bpm: nuevoBpmCancion.trim() || null,
      compas: nuevoCompasCancion || null,
      tipo_set: nuevoTipoSetCancion || null,
      etiquetas: etiquetasActuales,
      letra: seccionesEditorCancion.map(s => `[${s.titulo.trim().toUpperCase() || "SECCIÓN"}]\n${s.letra || ""}`).join("\n\n"),
      sede_id: sedeIdSeleccionada,
    };

    if (!organizacionId || !actorIntegranteId) {
      alert("No hay una organización y perfil activos.");
      return;
    }
    const { data: idGuardado, error: errorGuardado } = await supabase.rpc("soundteam_guardar_cancion_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
      p_repertorio_id: modoEdicionCancion && idCancionEditando !== null ? idCancionEditando : null,
      p_titulo: cancion.titulo,
      p_artista: cancion.artista,
      p_tono: cancion.tono,
      p_bpm: cancion.bpm,
      p_etiquetas: cancion.etiquetas,
      p_letra: cancion.letra,
      p_tipo_set: cancion.tipo_set,
      p_compas: cancion.compas,
    });
    if (errorGuardado) {
      const mensaje = String(errorGuardado.message || "");
      alert(mensaje.toLocaleLowerCase("es-CO").includes("ya existe una canción con ese título")
        ? "Ya existe una canción con ese título. Revisa el repertorio."
        : `No se pudo guardar la canción: ${mensaje}`);
      return;
    }
    if (!idGuardado) {
      alert("El servidor no confirmó el guardado de la canción.");
      return;
    }

    await cargarRepertorioSupabase();
    setModoEdicionCancion(false);
    setMostrarFormularioCancion(false);
    setIdCancionEditando(null);
    setCancionSeleccionadaDetalle(null);
    setNuevoTituloCancion("");
    setNuevoArtistaCancion("");
    setNuevoTonoCancion("");
    setNuevoBpmCancion("");
    setNuevoCompasCancion("");
    setNuevoTipoSetCancion("");
    setNuevaLetraCancion("");
    setSeccionesEditorCancion([{ id: siguienteIdSeccion.current++, titulo: "ESTROFA 1", letra: "" }]);
    setEtiquetasActuales([]);
    alert(modoEdicionCancion ? "Canción actualizada." : "Canción guardada.");
  };

  const eliminarCancionRepertorio = async (id) => {
    if (!puedeGestionarRepertorio) {
      alert("No tienes permisos para eliminar canciones.");
      return;
    }
    if (!confirm("¿Deseas eliminar esta canción del repertorio?")) return;

    if (!organizacionId || !actorIntegranteId) {
      alert("No hay una organización y perfil activos.");
      return;
    }
    const { error } = await supabase.rpc("soundteam_eliminar_cancion_v2", {
      p_organizacion_id: organizacionId,
      p_actor_integrante_id: actorIntegranteId,
      p_repertorio_id: id,
    });
    if (error) {
      alert(`No se pudo eliminar la canción: ${error.message}`);
      return;
    }
    await cargarRepertorioSupabase();
    setCancionSeleccionadaDetalle(null);
    alert("Canción eliminada.");
  };

  const mesNumStr = String(mesSeleccionadoObj.mesIndex + 1).padStart(2, "0");
  const fechaActualClave = `${mesSeleccionadoObj.year}-${mesNumStr}-${diaSeleccionado < 10 ? "0" + diaSeleccionado : diaSeleccionado}`;
  const serviciosDelDia = servicios.filter((s) => s.fecha === fechaActualClave);

  const usuarioEstaPostuladoEnFecha = (fechaStr) => {
    const servs = servicios.filter((s) => s.fecha === fechaStr);
    for (const serv of servs) {
      const vp = serv.voces?.principal;
      const coros = serv.voces?.coros || "";
      const piano = serv.instrumentos?.piano;
      const guitarra = serv.instrumentos?.guitarra;
      const bajo = serv.instrumentos?.bajo;
      const bateria = serv.instrumentos?.bateria;
      if (vp === usuario || coros.includes(usuario) || piano === usuario || guitarra === usuario || bajo === usuario || bateria === usuario) {
        return true;
      }
    }
    return false;
  };

  const obtenerDiasDelMesDinamico = (mIndex, year) => {
    let totalDias = new Date(year, mIndex + 1, 0).getDate();
    let lista = [];
    let primerDiaIndex = new Date(year, mIndex, 1).getDay();
    for (let i = 0; i < primerDiaIndex; i++) { lista.push({ vacio: true, id: `vacio-${i}` }); }
    for (let d = 1; d <= totalDias; d++) {
      const dStr = d < 10 ? "0" + d : String(d);
      const mStr = String(mIndex + 1).padStart(2, "0");
      const claveFecha = `${year}-${mStr}-${dStr}`;
      const postulado = usuarioEstaPostuladoEnFecha(claveFecha);
      lista.push({ vacio: false, diaNum: d, postulado: postulado });
    }
    return lista;
  };

  const enviarPorWhatsApp = (servicio) => {
    const canciones = servicio.setlist || [];
    const obtenerTipo = (c) => (
      c.tipoSet ||
      repertorio.find((r) => r.titulo?.toLowerCase() === (c.titulo || "").toLowerCase())?.tipoSet ||
      "lenta"
    ).toLowerCase();

    const orden = servicio.ordenBloquesSetlist === "rapida-lenta"
      ? ["rapida", "lenta"]
      : ["lenta", "rapida"];

    let texto = `🎵 *${servicio.titulo}* (${diaSeleccionado} de ${mesSeleccionadoObj.nombre} ${mesSeleccionadoObj.year})\n\n`;

    orden.forEach((tipo) => {
      const grupo = canciones.filter((c) => obtenerTipo(c) === tipo);
      if (!grupo.length) return;

      texto += `*SETLIST (${grupo.length}):*\n`;
      texto += tipo === "lenta" ? "🕯️ *LENTAS*\n" : "⚡ *RÁPIDAS*\n";

      grupo.forEach((c, i) => {
        texto += `${i + 1}. ${c.titulo} (Tono: ${c.tono || "C"} | ${c.bpm || "120"} BPM)\n`;
      });
      texto += "\n";
    });

    if (!canciones.length) texto += "Sin canciones asignadas.\n";

    const url = "https://api.whatsapp.com/send?text=" + encodeURIComponent(texto);
    Linking.openURL(url).catch(() => { alert("No se pudo abrir WhatsApp."); });
  };

  const confirmarPostulacionRol = async (rol) => {
    if (idServicioPostulando === null) return;
    const servicioObjetivo = servicios.find((s) => s.id === idServicioPostulando);
    if (!servicioObjetivo) return;

    let nuevaVozP = servicioObjetivo.voces?.principal || "Sin asignar";
    let nuevosCoros = servicioObjetivo.voces?.coros ? servicioObjetivo.voces.coros.split(", ").map(c => c.trim()).filter((c) => c !== "Sin asignar" && c !== "") : [];
    let nuevoPiano = servicioObjetivo.instrumentos?.piano || "Sin asignar";
    let nuevaGuitarra = servicioObjetivo.instrumentos?.guitarra || "Sin asignar";
    let nuevoBajo = servicioObjetivo.instrumentos?.bajo || "Sin asignar";
    let nuevaBateria = servicioObjetivo.instrumentos?.bateria || "Sin asignar";

    if (rol === "vozPrincipal") { if (nuevaVozP !== "Sin asignar") { alert("⚠️ Voz Principal ocupada."); return; } nuevaVozP = usuario; }
    else if (rol === "coros") { if (nuevosCoros.length >= Number(servicioObjetivo.cuposCoros ?? 3)) { alert("⚠️ No hay más espacio en los coros."); return; } nuevosCoros.push(usuario); }
    else if (rol === "piano") { if (nuevoPiano !== "Sin asignar") { alert("⚠️ Piano ocupado."); return; } nuevoPiano = usuario; }
    else if (rol === "guitarra") { if (nuevaGuitarra !== "Sin asignar") { alert("⚠️ Guitarra ocupada."); return; } nuevaGuitarra = usuario; }
    else if (rol === "bajo") { if (nuevoBajo !== "Sin asignar") { alert("⚠️ Bajo ocupado."); return; } nuevoBajo = usuario; }
    else if (rol === "bateria") { if (nuevaBateria !== "Sin asignar") { alert("⚠️ Batería ocupada."); return; } nuevaBateria = usuario; }

    const nVoces = { principal: nuevaVozP, coros: nuevosCoros.length > 0 ? nuevosCoros.join(", ") : "Sin asignar" };
    const nInst = { piano: nuevoPiano, guitarra: nuevaGuitarra, bajo: nuevoBajo, bateria: nuevaBateria };

    if (!actorIntegranteId) { alert("No hay un perfil activo."); return; }
    const { error } = await supabase.rpc("soundteam_postularse_servicio_v2", {
      p_servicio_id: idServicioPostulando,
      p_integrante_id: actorIntegranteId,
      p_rol: rol,
    });
    if (error) {
      alert(`No se pudo registrar la postulación: ${error.message}`);
      return;
    }
    await cargarServiciosSupabase();
    await cargarAsignacionesServicio(idServicioPostulando);
    setModalPostularVisible(false);
    alert("Postulación realizada correctamente.");
  };


  const retirarPostulacion = async (servicioId, rol, integrante) => {
    if (!esAdminOLider) {
      alert("No tienes permiso para retirar integrantes.");
      return;
    }

    if (!confirm(`¿Retirar a ${integrante} de este puesto?`)) return;

    if (!actorIntegranteId) {
      alert("No se pudo validar tu perfil de administrador. Vuelve a ingresar e inténtalo de nuevo.");
      return;
    }
    const { data: asignacionesActuales, error: errorAsignaciones } = await supabase.rpc("soundteam_listar_asignaciones_servicio_v2", {
      p_servicio_id: Number(servicioId),
      p_integrante_id: actorIntegranteId,
    });
    if (errorAsignaciones) {
      alert(`No se pudo consultar la asignación: ${errorAsignaciones.message}`);
      return;
    }
    const coincidencias = (asignacionesActuales || []).filter(a =>
      String(a.rol || "") === String(rol || "") &&
      String(a.nombre || "").trim().toLowerCase() === String(integrante || "").trim().toLowerCase() &&
      a.integrante_id !== null && a.integrante_id !== undefined
    );
    if (coincidencias.length !== 1) {
      await cargarAsignacionesServicio(servicioId);
      alert(coincidencias.length > 1
        ? "Hay más de una asignación con ese nombre y puesto. No se retiró a nadie para evitar afectar a la persona equivocada."
        : "No se encontró la asignación exacta. Actualiza el servicio e inténtalo de nuevo.");
      return;
    }
    const { error } = await supabase.rpc("soundteam_retirar_asignacion_servicio_v2", {
      p_servicio_id: servicioId,
      p_actor_integrante_id: actorIntegranteId,
      p_objetivo_integrante_id: coincidencias[0].integrante_id,
      p_rol: rol,
    });

    if (error) {
      alert(`No se pudo retirar la postulación: ${error.message}`);
      return;
    }

    await cargarServiciosSupabase();
    await cargarAsignacionesServicio(servicioId);
    alert(`${integrante} fue retirado del puesto.`);
  };

  const detectarPantallasSalida = async () => {
    if (Platform.OS !== "web" || typeof window === "undefined") return;
    if (typeof window.getScreenDetails !== "function") {
      setPantallasSalida([]);
      pantallasSalidaRef.current = [];
      setEstadoDeteccionPantallas("Este navegador no permite detectar monitores. Abre la ventana y arrástrala manualmente al videobeam o televisor.");
      return;
    }
    try {
      const detalles = await window.getScreenDetails();
      const pantallas = Array.from(detalles.screens || []);
      pantallasSalidaRef.current = pantallas;
      const opciones = pantallas.map((pantalla, indice) => ({
        id: indice,
        nombre: `${pantalla.isPrimary ? "Principal" : "Pantalla"} ${indice + 1} · ${pantalla.width || pantalla.availWidth || "?"}×${pantalla.height || pantalla.availHeight || "?"}`,
        principal: !!pantalla.isPrimary,
      }));
      setPantallasSalida(opciones);
      const principal = Math.max(0, pantallas.findIndex(p => p.isPrimary));
      setSalidaCongregacion(principal);
      setSalidaMusicos(pantallas.length > 1 ? (principal === 0 ? 1 : 0) : principal);
      setEstadoDeteccionPantallas(pantallas.length > 1
        ? `Se detectaron ${pantallas.length} pantallas. Puedes asignar una a cada salida.`
        : "Se detectó una pantalla. Conecta el videobeam o televisor en modo escritorio extendido y vuelve a detectar.");
    } catch (error) {
      setEstadoDeteccionPantallas(error?.name === "NotAllowedError"
        ? "No se concedió permiso para consultar las pantallas. Puedes permitirlo en el navegador o mover las ventanas manualmente."
        : `No se pudieron consultar las pantallas: ${error?.message || "permiso no disponible"}. Usa el movimiento manual de ventanas.`);
    }
  };

  const abrirVentanaEnPantalla = (url, nombre, indicePantalla) => {
    const ventana = window.open(url, nombre, "popup=yes,width=1280,height=800,toolbar=no,menubar=no,location=no,status=no,scrollbars=no,resizable=yes");
    if (!ventana) return null;
    const pantalla = pantallasSalidaRef.current[indicePantalla];
    if (pantalla) {
      try {
        ventana.moveTo(pantalla.availLeft ?? pantalla.left ?? 0, pantalla.availTop ?? pantalla.top ?? 0);
        ventana.resizeTo(pantalla.availWidth || 1280, pantalla.availHeight || 800);
        ventana.focus();
      } catch (_) {
        setMensajeProyeccion("La ventana se abrió, pero el navegador bloqueó su ubicación automática. Arrástrala a la pantalla seleccionada.");
      }
    }
    return ventana;
  };

  const abrirProyeccion = () => {
    if (Platform.OS !== "web" || typeof window === "undefined") {
      setMensajeProyeccion("Abre SoundTeam desde Safari o un navegador para crear la pantalla de proyección.");
      return;
    }

    if (canalProyeccionRef.current) {
      canalProyeccionRef.current.send({ type: "broadcast", event: "cerrar", payload: {} });
      supabase.removeChannel(canalProyeccionRef.current);
      canalProyeccionRef.current = null;
    }
    if (ventanaProyeccionRef.current && !ventanaProyeccionRef.current.closed) {
      ventanaProyeccionRef.current.close();
    }

    const id = window.crypto && typeof window.crypto.randomUUID === "function"
      ? window.crypto.randomUUID()
      : `${Date.now()}-${Math.random().toString(36).slice(2)}`;

    const url = new URL(window.location.href);
    url.searchParams.set("soundTeamProjection", id);
    url.searchParams.set("soundTeamProjectionMode", "letras");
    url.hash = "";

    idProyeccionRef.current = id;
    setEnlaceProyeccion(url.toString());

    const ventana = salidaCongregacionActiva
      ? abrirVentanaEnPantalla(url.toString(), `soundteam-proyeccion-${id}`, salidaCongregacion)
      : null;
    ventanaProyeccionRef.current = ventana || null;

    const canal = supabase.channel(`soundteam-proyeccion-${id}`);
    canalProyeccionRef.current = canal;

    canal.on("broadcast", { event: "solicitar_estado" }, () => {
      publicarEstadoProyeccion(canal);
    });

    canal.subscribe(status => {
      if (status === "SUBSCRIBED") {
        setProyeccionAbierta(true);
        publicarEstadoProyeccion(canal);
        setMensajeProyeccion(
          ventana
            ? "Sesión conectada. Mueve la ventana de congregación a su pantalla y activa pantalla completa. La pantalla de músicos se abre por separado."
            : salidaCongregacionActiva
              ? "Sesión creada, pero el navegador bloqueó la ventana de congregación. Puedes abrirla desde el enlace. La pantalla de músicos está disponible por separado."
              : "Sesión de proyección iniciada sin enviar contenido al videobeam. Ya puedes abrir únicamente la pantalla de músicos para el ensayo."
        );
      } else if (status === "CHANNEL_ERROR" || status === "TIMED_OUT") {
        setProyeccionAbierta(false);
        setMensajeProyeccion("No se pudo conectar la proyección. Revisa la conexión e inténtalo de nuevo.");
      }
    });
  };

  const abrirPantallaMusicos = () => {
    if (Platform.OS !== "web" || typeof window === "undefined" || !enlaceProyeccion) return;
    const url = new URL(enlaceProyeccion);
    url.searchParams.set("soundTeamProjectionMode", "letras_acordes");
    const pantallaDestino = musicosEnVideobeam ? salidaCongregacion : salidaMusicos;
    abrirVentanaEnPantalla(url.toString(), "soundteam-proyeccion-musicos", pantallaDestino);
  };

  const cerrarProyeccion = async () => {
    const canal = canalProyeccionRef.current;
    if (canal) {
      try {
        await canal.send({ type: "broadcast", event: "cerrar", payload: {} });
      } catch (_) {}
      await supabase.removeChannel(canal);
    }

    const ventana = ventanaProyeccionRef.current;
    if (ventana && !ventana.closed) ventana.close();

    canalProyeccionRef.current = null;
    ventanaProyeccionRef.current = null;
    idProyeccionRef.current = null;
    setProyeccionAbierta(false);
    setEnlaceProyeccion("");
    setMensajeProyeccion("");
  };

  const desplazarLetraProyectada = (direccion) => {
    const canal = canalProyeccionRef.current;
    if (!canal || !proyeccionAbierta) return;
    canal.send({
      type: "broadcast",
      event: "desplazar",
      payload: { delta: direccion * 360 }
    });
  };

  const volverAlInicioDeProyeccion = () => {
    const canal = canalProyeccionRef.current;
    if (!canal || !proyeccionAbierta) return;
    canal.send({ type: "broadcast", event: "inicio_letra", payload: {} });
  };

  const copiarEnlaceApp = async () => {
    const enlaceApp = "https://soundteam-eta.vercel.app";
    if (typeof navigator !== "undefined" && navigator.clipboard?.writeText) {
      try {
        await navigator.clipboard.writeText(enlaceApp);
        setMensajeInvitacion("¡Enlace de SoundTeam copiado! Compártelo con tu equipo.");
        return;
      } catch (_) {}
    }
    if (Platform.OS === "web" && typeof document !== "undefined") {
      const campoTemporal = document.createElement("textarea");
      campoTemporal.value = enlaceApp;
      campoTemporal.style.position = "fixed";
      campoTemporal.style.opacity = "0";
      document.body.appendChild(campoTemporal);
      campoTemporal.select();
      const copiado = document.execCommand("copy");
      document.body.removeChild(campoTemporal);
      if (copiado) {
        setMensajeInvitacion("¡Enlace de SoundTeam copiado! Compártelo con tu equipo.");
        return;
      }
    }
    setMensajeInvitacion("No se pudo copiar automáticamente. Enlace: " + enlaceApp);
  };

  const copiarEnlaceProyeccion = async () => {
    if (!enlaceProyeccion || typeof navigator === "undefined") {
      setMensajeProyeccion("No se pudo preparar el enlace de proyección.");
      return;
    }

    if (navigator.share) {
      try {
        await navigator.share({
          title: "Proyección de SoundTeam",
          url: enlaceProyeccion
        });
        setMensajeProyeccion("Enlace compartido con el equipo de proyección.");
        return;
      } catch (error) {
        if (error?.name === "AbortError") return;
      }
    }

    if (navigator.clipboard) {
      try {
        await navigator.clipboard.writeText(enlaceProyeccion);
        setMensajeProyeccion("Enlace copiado. Ábrelo en el navegador del equipo conectado al videobeam.");
        return;
      } catch (_) {}
    }

    setMensajeProyeccion("Copia manualmente el enlace que aparece debajo.");
  };

  const copiarEnlacePantallaMusicos = async () => {
    if (!enlaceProyeccion || typeof window === "undefined") {
      setMensajeProyeccion("Primero abre la sesión de proyección para generar el enlace de músicos.");
      return;
    }

    const urlMusicos = new URL(enlaceProyeccion);
    urlMusicos.searchParams.set("soundTeamProjectionMode", "letras_acordes");
    const enlaceMusicos = urlMusicos.toString();

    if (navigator.clipboard?.writeText) {
      try {
        await navigator.clipboard.writeText(enlaceMusicos);
        setMensajeProyeccion("Enlace para pantalla de músicos copiado. Ábrelo en el navegador del monitor de músicos.");
        return;
      } catch (_) {}
    }

    const campoTemporal = document.createElement("textarea");
    campoTemporal.value = enlaceMusicos;
    campoTemporal.style.position = "fixed";
    campoTemporal.style.opacity = "0";
    document.body.appendChild(campoTemporal);
    campoTemporal.select();
    const copiado = document.execCommand("copy");
    document.body.removeChild(campoTemporal);
    setMensajeProyeccion(copiado
      ? "Enlace para pantalla de músicos copiado."
      : "No se pudo copiar automáticamente. Enlace para músicos: " + enlaceMusicos);
  };

  const fondoRecibidoPublico = modoPantallaProyeccion === "letras" ? datosProyeccion?.fondoPublico : null;
  const estiloFondoRecibido = fondoRecibidoPublico?.preset && estilosFondosPublico[fondoRecibidoPublico.preset]
    ? estilosFondosPublico[fondoRecibidoPublico.preset]
    : estilosFondosPublico.negro;
  const overlayFondoRecibido = Math.max(0, Math.min(85, Number(fondoRecibidoPublico?.darkness ?? 48))) / 100;

  const renderLetraMusicosColoreada = (texto) => {
    const patronSeccion = /^\s*\[(INTRO(?:DUCCIÓN)?|V\s*\d+|ESTROFA(?:\s*\d+)?|VERSO(?:\s*\d+)?|CORO(?:\s*\d+)?|ESTRIBILLO|PRE[\s-]?CORO|POST[\s-]?CORO|PUENTE(?:\s*\d+)?|INTERLUDIO|INSTRUMENTAL|FINAL|OUTRO|CODA|VUELTA|VAMP|BREAKDOWN|TAG)\]\s*$/i;
    return String(texto || "").split("\n").map((linea, indiceLinea, lineas) => {
      const seccion = linea.trim().match(patronSeccion);
      if (seccion) {
        return <Text key={"sec-" + indiceLinea} style={{ color: "#FBBF24", fontWeight: "900" }}>{seccion[1].toUpperCase()}{indiceLinea < lineas.length - 1 ? "\n" : ""}</Text>;
      }
      const partes = linea.split(/(\[[^\]]*\])/g);
      return <Text key={"linea-" + indiceLinea} style={{ color: "#FFFFFF" }}>{partes.map((parte, indiceParte) => {
        const contenidoCorchetes = parte.match(/^\[([^\]]*)\]$/);
        if (contenidoCorchetes) {
          return <Text key={indiceParte} style={{ color: "#FF5B5B", fontWeight: "900" }}>{contenidoCorchetes[1]}</Text>;
        }
        return parte;
      })}{indiceLinea < lineas.length - 1 ? "\n" : ""}</Text>;
    });
  };

  if (!sesionIniciada && !esModoProyeccion) {
    return (
      <View style={[styles.loginContainer, { backgroundColor: t.bg }]}>
        <View style={[styles.loginCard, { backgroundColor: t.cardBg, borderColor: t.border }]}>
          <Text style={[styles.loginTitle, { color: t.textMain }]}>SoundTeam</Text>
          <Text style={[styles.loginSubtitle, { color: t.textSub }]}>{perfilesDisponibles.length ? "Selecciona tu organización y perfil" : "Inicio de Sesión"}</Text>
          {perfilesDisponibles.length > 0 ? (
            <View style={{ marginTop: 16, gap: 10 }}>
              <Text style={{ color: t.textSub, fontSize: 12, lineHeight: 18 }}>Tu cuenta tiene {perfilesDisponibles.length} perfil(es) activo(s). Elige con cuál vas a trabajar.</Text>
              {perfilesDisponibles.map((perfil) => (
                <TouchableOpacity key={`${perfil.organizacion_id}-${perfil.integrante_id}`} onPress={() => activarPerfilSeleccionado(perfil)} style={{ backgroundColor: t.bg, borderColor: t.primary, borderWidth: 1, borderRadius: 12, padding: 14 }}>
                  <Text style={{ color: t.textMain, fontSize: 15, fontWeight: "800" }}>{perfil.organizacion_nombre}</Text>
                  <Text style={{ color: t.textSub, fontSize: 12, marginTop: 5 }}>{perfil.perfil_nombre} · {perfil.sede_id} · {String(perfil.rol_organizacion || "miembro").replace("_", " ")}</Text>
                </TouchableOpacity>
              ))}
              <TouchableOpacity onPress={handleLogout} style={{ padding: 10, alignItems: "center" }}>
                <Text style={{ color: t.textSub, fontSize: 12, fontWeight: "700" }}>Cerrar sesión</Text>
              </TouchableOpacity>
            </View>
          ) : sesionAuthSinPerfil ? (
            <View style={{ marginTop: 16 }}>
              <Text style={{ color: t.textSub, fontSize: 12, lineHeight: 18, marginBottom: 12 }}>Iniciaste sesión correctamente. Para vincular tu cuenta, pega aquí el token de invitación. Debes usar el mismo correo al que fue creada.</Text>
              <Text style={[styles.inputLabel, { color: t.textMain }]}>Token de invitación</Text>
              <TextInput
                style={[styles.loginInput, { backgroundColor: t.bg, borderColor: t.border, color: t.textMain }]}
                placeholder="Pega el token de 64 caracteres"
                placeholderTextColor={t.textSub}
                autoCapitalize="none"
                autoCorrect={false}
                value={tokenInvitacionInput}
                onChangeText={setTokenInvitacionInput}
              />
              <TouchableOpacity style={[styles.loginButton, { backgroundColor: t.primary, marginTop: 8 }]} onPress={aceptarInvitacion} disabled={cargandoAuth}>
                <Text style={styles.loginButtonText}>{cargandoAuth ? "Validando invitación..." : "Aceptar invitación"}</Text>
              </TouchableOpacity>
              {!!mensajeAuth && <Text style={{ color: "#16A34A", fontSize: 12, marginTop: 8 }}>{mensajeAuth}</Text>}
              {!!errorAuth && <Text accessibilityRole="alert" style={{ color: "#EF4444", fontSize: 12, marginTop: 8 }}>{errorAuth}</Text>}
              <TouchableOpacity onPress={handleLogout} style={{ padding: 10, alignItems: "center" }}>
                <Text style={{ color: t.textSub, fontSize: 12, fontWeight: "700" }}>Cerrar sesión</Text>
              </TouchableOpacity>
            </View>
          ) : (
          <>
          <Text style={[styles.inputLabel, { color: t.textMain }]}>📧 Usuario / Correo</Text>
          <TextInput
            style={[styles.loginInput, { backgroundColor: t.bg, borderColor: t.border, color: t.textMain }]}
            placeholder="correo@ejemplo.com"
            placeholderTextColor={t.textSub}
            autoCapitalize="none"
            value={emailInput}
            onChangeText={setEmailInput}
          />

{!modoRecuperacionPassword && (
          <>
          <Text style={[styles.inputLabel, { color: t.textMain }]}>🔑 Contraseña</Text>
          <TextInput
            style={[styles.loginInput, { backgroundColor: t.bg, borderColor: t.border, color: t.textMain }]}
            placeholder="Tu contraseña"
            placeholderTextColor={t.textSub}
            secureTextEntry
            value={passwordInput}
            onChangeText={setPasswordInput}
          />
          </>
          )}

{!modoRecuperacionPassword && (
          <View style={{ marginTop: 6 }}>
            {!modoRegistro && <TouchableOpacity
              onPress={handleRecuperarPassword}
              disabled={cargandoAuth}
              style={{ alignSelf: "flex-end", paddingVertical: 8 }}
            >
              <Text style={{ color: t.primary, fontSize: 13, fontWeight: "bold" }}>¿Olvidaste tu contraseña?</Text>
            </TouchableOpacity>}
            <TouchableOpacity
              style={[styles.loginButton, { backgroundColor: t.primary, marginBottom: 10 }]}
              onPress={modoRegistro ? handleRegistro : handleLogin}
              disabled={cargandoAuth}
            >
              <Text style={styles.loginButtonText}>{cargandoAuth ? "Procesando..." : modoRegistro ? "Crear cuenta" : "Iniciar sesión"}</Text>
            </TouchableOpacity>
            <TouchableOpacity onPress={() => { setModoRegistro(v => !v); setErrorAuth(""); setMensajeAuth(""); }} style={{ paddingVertical: 9, alignItems: "center" }}>
              <Text style={{ color: t.primary, fontSize: 12, fontWeight: "800" }}>{modoRegistro ? "Ya tengo una cuenta · Iniciar sesión" : "¿Primera vez? · Crear cuenta"}</Text>
            </TouchableOpacity>
            {!modoRegistro && <TouchableOpacity
              style={[styles.loginButton, { backgroundColor: "#FFFFFF", borderWidth: 1, borderColor: "#D1D5DB", marginTop: 4 }]}
              onPress={handleGoogleLogin}
              disabled={cargandoAuth}
            >
              <Text style={{ color: "#202124", fontSize: 14, fontWeight: "bold", textAlign: "center" }}>
                G  Iniciar sesión con Google
              </Text>
            </TouchableOpacity>}

            {!!mensajeAuth && (
              <Text style={{ color: "#16A34A", fontSize: 12, marginTop: 8 }}>{mensajeAuth}</Text>
            )}
            {!!errorAuth && (
              <Text accessibilityRole="alert" style={{ color: "#EF4444", fontSize: 12, marginTop: 8 }}>
                {errorAuth}
              </Text>
            )}
          </View>
          )}
          {modoRecuperacionPassword && (
            <View style={{ marginTop: 12 }}>
              <Text style={{ color: t.textSub, fontSize: 12, lineHeight: 18, marginBottom: 10 }}>{cambioPasswordTemporal ? "Por seguridad, esta contraseña temporal solo permite ingresar una vez y tiene una vigencia máxima de 24 horas. Define ahora tu contraseña personal." : "Define una nueva contraseña para recuperar el acceso."}</Text>
              {!!mensajeAuth && <Text style={{ color: "#16A34A", fontSize: 12, marginBottom: 8 }}>{mensajeAuth}</Text>}
              {!!errorAuth && <Text accessibilityRole="alert" style={{ color: "#EF4444", fontSize: 12, marginBottom: 8 }}>{errorAuth}</Text>}
              <Text style={[styles.inputLabel, { color: t.textMain }]}>Nueva contraseña</Text>
              <TextInput
                style={[styles.loginInput, { backgroundColor: t.bg, borderColor: t.border, color: t.textMain }]}
                placeholder="Mínimo 8 caracteres"
                placeholderTextColor={t.textSub}
                secureTextEntry
                value={nuevaPassword}
                onChangeText={setNuevaPassword}
              />
              <Text style={[styles.inputLabel, { color: t.textMain }]}>Confirmar contraseña</Text>
              <TextInput
                style={[styles.loginInput, { backgroundColor: t.bg, borderColor: t.border, color: t.textMain }]}
                placeholder="Repite la contraseña"
                placeholderTextColor={t.textSub}
                secureTextEntry
                value={confirmarNuevaPassword}
                onChangeText={setConfirmarNuevaPassword}
              />
              <TouchableOpacity
                style={[styles.loginButton, { backgroundColor: t.primary, marginTop: 10 }]}
                onPress={handleActualizarPassword}
                disabled={cargandoAuth}
              >
                <Text style={styles.loginButtonText}>{cargandoAuth ? "Actualizando..." : "Guardar nueva contraseña"}</Text>
              </TouchableOpacity>
            </View>
          )}
          </>
          )}

        </View>
      </View>
    );
  }

  return (
    <View style={[styles.container, { backgroundColor: esModoProyeccion ? "#000000" : t.bg, ...(esModoProyeccion ? { position: "relative" } : {}) }]}>
      {sesionIniciada && !esModoProyeccion && (
        <>
          {modalAsignarServicioVisible && (
            <View style={{ position: "absolute", top: 0, left: 0, right: 0, bottom: 0, zIndex: 10040, backgroundColor: "rgba(0,0,0,0.72)", justifyContent: "center", alignItems: "center", padding: 18 }}>
              <View style={{ width: "100%", maxWidth: 430, maxHeight: "82%", backgroundColor: t.cardBg, borderColor: t.primary, borderWidth: 1, borderRadius: 16, padding: 16 }}>
                <Text style={{ color: t.textMain, fontSize: 16, fontWeight: "900", marginBottom: 5 }}>Programar integrante</Text>
                <Text style={{ color: t.textSub, fontSize: 11, marginBottom: 12 }}>Puesto: {rolAsignarObjetivo}</Text>
                <ScrollView style={{ maxHeight: 350 }}>
                  {integrantes.filter(m => m.estadoMembresia === "activo" && String(m.sedeId || "general") === String(servicios.find(s => String(s.id) === String(servicioAsignarObjetivo))?.sedeId || "") && Array.isArray(m.rolesMusicales) && m.rolesMusicales.includes(rolAsignarObjetivo)).length === 0 && <Text style={{ color: t.textSub, fontSize: 12, padding: 12, textAlign: "center" }}>No hay integrantes activos de esta sede con ese rol musical.</Text>}
                  {integrantes.filter(m => m.estadoMembresia === "activo" && String(m.sedeId || "general") === String(servicios.find(s => String(s.id) === String(servicioAsignarObjetivo))?.sedeId || "") && Array.isArray(m.rolesMusicales) && m.rolesMusicales.includes(rolAsignarObjetivo)).map(m => (
                    <TouchableOpacity key={m.id} onPress={() => setIntegranteAsignarId(String(m.id))} style={{ padding: 11, borderRadius: 9, borderWidth: 1, borderColor: String(m.id) === integranteAsignarId ? t.primary : t.border, backgroundColor: String(m.id) === integranteAsignarId ? t.primary + "22" : t.bg, marginBottom: 6 }}>
                      <Text style={{ color: t.textMain, fontWeight: "700", fontSize: 12 }}>{m.nombre}</Text>
                    </TouchableOpacity>
                  ))}
                </ScrollView>
                <View style={{ flexDirection: "row", gap: 8, marginTop: 12 }}>
                  <TouchableOpacity disabled={asignandoIntegrante} onPress={confirmarAsignacionServicio} style={{ flex: 1, backgroundColor: t.primary, borderRadius: 9, padding: 11, alignItems: "center", opacity: asignandoIntegrante ? 0.6 : 1 }}><Text style={{ color: "#FFFFFF", fontWeight: "900", fontSize: 11 }}>{asignandoIntegrante ? "Guardando..." : "Programar"}</Text></TouchableOpacity>
                  <TouchableOpacity onPress={() => setModalAsignarServicioVisible(false)} style={{ flex: 1, backgroundColor: t.bg, borderColor: t.border, borderWidth: 1, borderRadius: 9, padding: 11, alignItems: "center" }}><Text style={{ color: t.textMain, fontWeight: "800", fontSize: 11 }}>Cancelar</Text></TouchableOpacity>
                </View>
              </View>
            </View>
          )}
        </>
      )}
      {esModoProyeccion && !proyeccionEnPantallaCompleta && (
        <View pointerEvents="box-none" style={{ position: "absolute", top: 0, left: 0, right: 0, zIndex: 9999, alignItems: "center", paddingTop: 18 }}>
          <TouchableOpacity
            onPress={activarPantallaCompletaProyeccion}
            accessibilityRole="button"
            accessibilityLabel="Entrar a pantalla completa"
            style={{ backgroundColor: "rgba(15, 23, 42, 0.92)", borderColor: "rgba(148, 163, 184, 0.55)", borderWidth: 1, borderRadius: 999, paddingHorizontal: 20, paddingVertical: 11 }}
          >
            <Text style={{ color: "#FFFFFF", fontSize: 13, fontWeight: "800", letterSpacing: 0.4 }}>⛶  Entrar a pantalla completa</Text>
          </TouchableOpacity>
        </View>
      )}
      {esModoProyeccion ? (
        datosProyeccion?.modoPresentacion === "diapositivas" ? (
          <View style={{ flex: 1, width: "100%", minHeight: "100vh", backgroundColor: modoPantallaProyeccion === "letras" ? estiloFondoRecibido.backgroundColor : "#000000", ...(modoPantallaProyeccion === "letras" ? { backgroundImage: estiloFondoRecibido.backgroundImage } : {}), justifyContent: "center", alignItems: "center", paddingHorizontal: Math.max(24, anchoVentana * 0.06), paddingVertical: 24, overflow: "hidden" }}>
            {modoPantallaProyeccion === "letras" && !!fondoRecibidoPublico?.image && <Image source={{ uri: fondoRecibidoPublico.image }} resizeMode="cover" style={{ position: "absolute", top: 0, right: 0, bottom: 0, left: 0, width: "100%", height: "100%" }} />}
            {modoPantallaProyeccion === "letras" && overlayFondoRecibido > 0 && <View pointerEvents="none" style={{ position: "absolute", top: 0, right: 0, bottom: 0, left: 0, backgroundColor: `rgba(0,0,0,${overlayFondoRecibido})` }} />}
            {modoPantallaProyeccion === "letras_acordes" && !!datosProyeccion?.seccion && <Text style={{ color: "#FBBF24", fontSize: Math.max(14, Math.min(24, anchoVentana * 0.018)), fontWeight: "900", textAlign: "center", marginBottom: 22, letterSpacing: 2 }}>{datosProyeccion.seccion}</Text>}
            <Text selectable style={{ color: "#FFFFFF", fontSize: Math.max(30, Math.min(72, anchoVentana * 0.052)), lineHeight: Math.max(44, Math.min(96, anchoVentana * 0.068)), fontWeight: "600", textAlign: "center", width: "100%", maxWidth: 1600 }}>
              {modoPantallaProyeccion === "letras_acordes" ? renderLetraMusicosColoreada(datosProyeccion?.letra || "") : (datosProyeccion?.letra || "")}
            </Text>
            {modoPantallaProyeccion === "letras_acordes" && !!datosProyeccion?.siguienteSeccion && <View style={{ width: "100%", maxWidth: 1100, marginTop: 26, paddingHorizontal: 18, paddingVertical: 13, borderRadius: 12, borderWidth: 1, borderColor: "rgba(103, 232, 249, 0.55)", backgroundColor: "rgba(15, 35, 55, 0.88)" }}><Text style={{ color: "#67E8F9", fontSize: 13, fontWeight: "900", textAlign: "center", letterSpacing: 1.5, marginBottom: 5 }}>SIGUIENTE · {datosProyeccion.siguienteSeccion.titulo}</Text><Text numberOfLines={4} style={{ color: "#DCE7F8", fontSize: Math.max(15, Math.min(24, anchoVentana * 0.019)), lineHeight: Math.max(22, Math.min(34, anchoVentana * 0.027)), textAlign: "center" }}>{renderLetraMusicosColoreada(datosProyeccion.siguienteSeccion.letra || "")}</Text><Text style={{ color: "#67E8F9", fontSize: 10, fontWeight: "800", textAlign: "right", marginTop: 5 }}>ENTRADA EN {datosProyeccion.siguienteSeccion.restantes}</Text></View>}
          </View>
        ) : (
          <View style={{ flex: 1, width: "100%", minHeight: "100vh", backgroundColor: modoPantallaProyeccion === "letras" ? estiloFondoRecibido.backgroundColor : "#000000", ...(modoPantallaProyeccion === "letras" ? { backgroundImage: estiloFondoRecibido.backgroundImage } : {}), overflow: "hidden" }}>
            {modoPantallaProyeccion === "letras" && !!fondoRecibidoPublico?.image && <Image source={{ uri: fondoRecibidoPublico.image }} resizeMode="cover" style={{ position: "absolute", top: 0, right: 0, bottom: 0, left: 0, width: "100%", height: "100%" }} />}
            {modoPantallaProyeccion === "letras" && overlayFondoRecibido > 0 && <View pointerEvents="none" style={{ position: "absolute", top: 0, right: 0, bottom: 0, left: 0, backgroundColor: `rgba(0,0,0,${overlayFondoRecibido})` }} />}
            <ScrollView
              ref={scrollProyeccionRef}
              onScroll={event => { posicionScrollProyeccionRef.current = event.nativeEvent.contentOffset.y; }}
              scrollEventThrottle={16}
              contentContainerStyle={{ flexGrow: 1, justifyContent: "center", alignItems: "center", paddingHorizontal: Math.max(24, anchoVentana * 0.06), paddingVertical: 36 }}
            >
              {modoPantallaProyeccion === "letras_acordes" && !!datosProyeccion?.seccion && datosProyeccion?.totalSecciones > 1 && <Text style={{ color: "#FBBF24", fontSize: Math.max(14, Math.min(24, anchoVentana * 0.018)), fontWeight: "900", textAlign: "center", marginBottom: 18, letterSpacing: 2 }}>{datosProyeccion.seccion}</Text>}
              <Text selectable style={{ color: "#FFFFFF", fontSize: Math.max(26, Math.min(64, anchoVentana * 0.045)), lineHeight: Math.max(39, Math.min(88, anchoVentana * 0.063)), fontWeight: "600", textAlign: "center", width: "100%", maxWidth: 1600 }}>
                {modoPantallaProyeccion === "letras_acordes" ? renderLetraMusicosColoreada(datosProyeccion?.letra || "") : (datosProyeccion?.letra || "")}
              </Text>
              {modoPantallaProyeccion === "letras_acordes" && !!datosProyeccion?.siguienteSeccion && <View style={{ width: "100%", maxWidth: 1100, marginTop: 30, paddingHorizontal: 18, paddingVertical: 15, borderRadius: 12, borderWidth: 1, borderColor: "rgba(103, 232, 249, 0.55)", backgroundColor: "rgba(15, 35, 55, 0.92)" }}><Text style={{ color: "#67E8F9", fontSize: 14, fontWeight: "900", textAlign: "center", letterSpacing: 1.5, marginBottom: 7 }}>SIGUIENTE · {datosProyeccion.siguienteSeccion.titulo}</Text><Text numberOfLines={4} style={{ color: "#DCE7F8", fontSize: Math.max(16, Math.min(26, anchoVentana * 0.02)), lineHeight: Math.max(24, Math.min(36, anchoVentana * 0.028)), textAlign: "center" }}>{renderLetraMusicosColoreada(datosProyeccion.siguienteSeccion.letra || "")}</Text><Text style={{ color: "#67E8F9", fontSize: 10, fontWeight: "800", textAlign: "right", marginTop: 6 }}>ENTRADA EN {datosProyeccion.siguienteSeccion.restantes}</Text></View>}
            </ScrollView>
          </View>
        )
      ) : (
        <>
      {!!errorDatos && (
        <TouchableOpacity onPress={() => setErrorDatos("")} style={{ padding: 8, backgroundColor: "#7F1D1D" }}>
          <Text style={{ color: "#FFFFFF", fontSize: 12 }}>{errorDatos} · Toca para cerrar</Text>
        </TouchableOpacity>
      )}
      {modoEnVivoActivo ? (
        <View style={[styles.teleprompterContainer, { backgroundColor: "#0B0F19" }]}>
          <View style={[styles.teleprompterTopBar, { backgroundColor: "#0F172A", borderBottomWidth: 1, borderBottomColor: "#263449", paddingVertical: 12 }]}>
            <View style={{ flexDirection: "row", alignItems: "center", gap: 9 }}>
              <View style={{ width: 9, height: 9, borderRadius: 5, backgroundColor: "#22C55E" }} />
              <View>
                <Text style={{ color: "#F8FAFC", fontSize: 12, fontWeight: "900", letterSpacing: 1 }}>SOUNDTEAM · EN VIVO</Text>
                <Text style={{ color: "#94A3B8", fontSize: 10, marginTop: 2 }}>{proyeccionAbierta ? "Pantalla externa conectada" : "Consola de dirección"}</Text>
              </View>
            </View>
            <View style={{ flexDirection: "row", alignItems: "center", gap: 12 }}>
              <Text style={{ color: "#94A3B8", fontSize: 11, fontWeight: "800" }}>
                {indiceCancionEnVivo + 1} / {setlistEnVivoActual.length}
              </Text>
              <TouchableOpacity
                style={[styles.teleprompterExitBtn, { paddingHorizontal: 13, paddingVertical: 9, borderRadius: 9 }]}
                onPress={() => { cerrarProyeccion(); setModoEnVivoActivo(false); setMetronomoActivo(false); setAvanceAutomaticoActivo(false); }}
              >
                <Text style={{ color: "#FFF", fontWeight: "bold", fontSize: 11 }}>✕ Salir</Text>
              </TouchableOpacity>
            </View>
          </View>

          <View style={{ backgroundColor: "#111827", paddingHorizontal: 14, paddingTop: 11, paddingBottom: 13, borderBottomWidth: 1, borderBottomColor: "#334155" }}>
            <Text style={{ color: "#94A3B8", fontSize: 9, fontWeight: "900", letterSpacing: 1.4, marginBottom: 8 }}>NAVEGACIÓN DEL REPERTORIO</Text>
            <View style={{ flexDirection: "row", alignItems: "center", gap: 10 }}>
              <TouchableOpacity
                style={[styles.teleprompterNavBtn, { flex: 1, minWidth: 0, minHeight: 48, backgroundColor: "#334155", borderRadius: 11 }, indiceCancionEnVivo === 0 && { opacity: 0.35 }]}
                disabled={indiceCancionEnVivo === 0}
                onPress={() => cambiarCancionEnVivo(-1)}
              >
                <Text style={{ color: "#FFF", fontWeight: "900", fontSize: 12 }}>← Canción anterior</Text>
              </TouchableOpacity>
              <View style={{ flex: 1.35, alignItems: "center", justifyContent: "center", paddingHorizontal: 4 }}>
                <Text numberOfLines={1} style={{ color: "#F8FAFC", fontSize: 12, fontWeight: "900", textAlign: "center" }}>
                  {(setlistEnVivoActual[indiceCancionEnVivo] || {}).titulo || "Sin canción"}
                </Text>
                <Text style={{ color: "#94A3B8", fontSize: 9, marginTop: 3 }}>Navegación de canciones</Text>
              </View>
              <TouchableOpacity
                style={[styles.teleprompterNavBtn, { flex: 1, minWidth: 0, minHeight: 48, backgroundColor: "#2563EB", borderRadius: 11 }, indiceCancionEnVivo >= setlistEnVivoActual.length - 1 && { opacity: 0.35 }]}
                disabled={indiceCancionEnVivo >= setlistEnVivoActual.length - 1}
                onPress={() => cambiarCancionEnVivo(1)}
              >
                <Text style={{ color: "#FFF", fontWeight: "900", fontSize: 12 }}>Canción siguiente →</Text>
              </TouchableOpacity>
            </View>
          </View>

          <ScrollView contentContainerStyle={styles.teleprompterScrollContent}>
            <View style={styles.teleprompterCard}>
              <View style={styles.teleprompterHeaderRow}>
                <View style={{ flex: 1, marginRight: 8 }}>
                  <Text style={{ color: "#38BDF8", fontSize: 9, fontWeight: "bold", marginBottom: 1 }}>EN VIVO:</Text>
                  <Text style={styles.teleprompterSongTitle} numberOfLines={1}>
                    {(setlistEnVivoActual[indiceCancionEnVivo] || {}).titulo || "Sin título"}
                  </Text>
                </View>
               </View>

              <View style={{ backgroundColor: "#0B1730", borderColor: "#334155", borderWidth: 1, borderRadius: 10, padding: 10, marginBottom: 10 }}>
                <TouchableOpacity onPress={() => setPanelSalidasAbierto(v => !v)} style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginBottom: panelSalidasAbierto ? 10 : 0 }}>
                  <View><Text style={{ color: "#F8FAFC", fontSize: 12, fontWeight: "900" }}>01 · PANTALLAS DE SALIDA</Text><Text style={{ color: "#94A3B8", fontSize: 9, marginTop: 3 }}>Destinos, modo ensayo y diseño de congregación</Text></View>
                  <Text style={{ color: "#7DD3FC", fontSize: 18, fontWeight: "900" }}>{panelSalidasAbierto ? "−" : "+"}</Text>
                </TouchableOpacity>
                {panelSalidasAbierto && <View>
                <TouchableOpacity onPress={detectarPantallasSalida} style={{ backgroundColor: "#1D4ED8", paddingVertical: 9, paddingHorizontal: 12, borderRadius: 8, alignSelf: "flex-start", marginBottom: 8 }}>
                  <Text style={{ color: "#FFFFFF", fontSize: 10, fontWeight: "800" }}>↻ Detectar pantallas conectadas</Text>
                </TouchableOpacity>
                <TouchableOpacity
                  onPress={() => setSalidaCongregacionActiva(v => !v)}
                  disabled={musicosEnVideobeam}
                  accessibilityRole="checkbox"
                  accessibilityState={{ checked: salidaCongregacionActiva }}
                  style={{ flexDirection: "row", alignItems: "center", gap: 9, paddingVertical: 9, paddingHorizontal: 10, borderRadius: 8, borderWidth: 1, borderColor: salidaCongregacionActiva ? "#0E7490" : "#475569", backgroundColor: salidaCongregacionActiva ? "rgba(14,116,144,0.16)" : "rgba(51,65,85,0.35)", marginBottom: 9, opacity: musicosEnVideobeam ? 0.45 : 1 }}
                >
                  <View style={{ width: 19, height: 19, borderRadius: 5, borderWidth: 1.5, borderColor: salidaCongregacionActiva ? "#67E8F9" : "#94A3B8", backgroundColor: salidaCongregacionActiva ? "#0E7490" : "transparent", alignItems: "center", justifyContent: "center" }}>
                    {salidaCongregacionActiva && <Text style={{ color: "#FFFFFF", fontSize: 13, fontWeight: "900", lineHeight: 16 }}>✓</Text>}
                  </View>
                  <View style={{ flex: 1 }}>
                    <Text style={{ color: "#F8FAFC", fontSize: 10, fontWeight: "900" }}>Enviar letras al videobeam / congregación</Text>
                    <Text style={{ color: "#94A3B8", fontSize: 9, marginTop: 2 }}>{salidaCongregacionActiva ? "Activado · se abrirá la salida de letras." : "Desactivado · podrás proyectar solo la pantalla de músicos."}</Text>
                  </View>
                </TouchableOpacity>
                <TouchableOpacity
                  onPress={() => {
                    const activar = !musicosEnVideobeam;
                    setMusicosEnVideobeam(activar);
                    if (activar) setSalidaCongregacionActiva(false);
                  }}
                  accessibilityRole="checkbox"
                  accessibilityState={{ checked: musicosEnVideobeam }}
                  style={{ flexDirection: "row", alignItems: "center", gap: 9, paddingVertical: 9, paddingHorizontal: 10, borderRadius: 8, borderWidth: 1, borderColor: musicosEnVideobeam ? "#7C3AED" : "#475569", backgroundColor: musicosEnVideobeam ? "rgba(124,58,237,0.2)" : "rgba(51,65,85,0.35)", marginBottom: 10 }}
                >
                  <View style={{ width: 19, height: 19, borderRadius: 5, borderWidth: 1.5, borderColor: musicosEnVideobeam ? "#C4B5FD" : "#94A3B8", backgroundColor: musicosEnVideobeam ? "#6D28D9" : "transparent", alignItems: "center", justifyContent: "center" }}>
                    {musicosEnVideobeam && <Text style={{ color: "#FFFFFF", fontSize: 13, fontWeight: "900", lineHeight: 16 }}>✓</Text>}
                  </View>
                  <View style={{ flex: 1 }}>
                    <Text style={{ color: "#F8FAFC", fontSize: 10, fontWeight: "900" }}>Usar videobeam para pantalla de músicos</Text>
                    <Text style={{ color: "#94A3B8", fontSize: 9, marginTop: 2 }}>{musicosEnVideobeam ? "Modo ensayo activo · el videobeam mostrará letras y acordes; la salida de congregación queda apagada." : "Actívalo en ensayos para mostrar letras y acordes de músicos en el videobeam."}</Text>
                  </View>
                </TouchableOpacity>
                {[
                  { titulo: "Videobeam / congregación", seleccionado: salidaCongregacion, cambiar: setSalidaCongregacion },
                  { titulo: musicosEnVideobeam ? "Monitor alternativo de músicos" : "Monitor de músicos", seleccionado: salidaMusicos, cambiar: setSalidaMusicos },
                ].map((salida, indice) => (
                  <View key={indice} style={{ marginBottom: 7 }}>
                    <Text style={{ color: "#CBD5E1", fontSize: 10, fontWeight: "800", marginBottom: 5 }}>{salida.titulo}</Text>
                    <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 6 }}>
                      {(pantallasSalida.length ? pantallasSalida : [{ id: 0, nombre: "Pantalla actual (manual)" }]).map(pantalla => (
                        <TouchableOpacity key={pantalla.id} onPress={() => salida.cambiar(pantalla.id)} style={{ backgroundColor: salida.seleccionado === pantalla.id ? "#0E7490" : "#334155", borderRadius: 7, paddingVertical: 7, paddingHorizontal: 9 }}>
                          <Text style={{ color: "#FFFFFF", fontSize: 9, fontWeight: "800" }}>{pantalla.nombre}</Text>
                        </TouchableOpacity>
                      ))}
                    </View>
                  </View>
                ))}
                <Text style={{ color: "#93C5FD", fontSize: 9 }}>{estadoDeteccionPantallas}</Text>
                <Text style={{ color: "#94A3B8", fontSize: 9, marginTop: 4 }}>La detección automática depende del navegador. Si no está disponible, conecta la pantalla en modo extendido y mueve la ventana manualmente.</Text>
                </View>}
                <TouchableOpacity onPress={() => setPanelAparienciaAbierto(v => !v)} style={{ borderTopWidth: 1, borderTopColor: "#334155", paddingTop: 11, marginTop: 5, marginBottom: panelAparienciaAbierto ? 9 : 0, flexDirection: "row", alignItems: "center", justifyContent: "space-between" }}>
                  <View>
                    <Text style={{ color: "#F8FAFC", fontSize: 11, fontWeight: "900" }}>02 · APARIENCIA DE CONGREGACIÓN</Text>
                    <Text style={{ color: "#94A3B8", fontSize: 9, marginTop: 3 }}>Fondo, imagen y oscurecimiento de la pantalla pública</Text>
                  </View>
                  <Text style={{ color: "#7DD3FC", fontSize: 18, fontWeight: "900" }}>{panelAparienciaAbierto ? "−" : "+"}</Text>
                </TouchableOpacity>
                {panelAparienciaAbierto && <View>
                <Text style={{ color: "#94A3B8", fontSize: 9, marginBottom: 9 }}>Este ajuste no modifica la pantalla de músicos. La letra se mantiene sincronizada.</Text>
                <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 6, marginBottom: 9 }}>
                  {[
                    { id: "negro", nombre: "Sin fondo" },
                    { id: "azul", nombre: "Azul profundo" },
                    { id: "violeta", nombre: "Violeta" },
                    { id: "amanecer", nombre: "Amanecer" },
                    { id: "naturaleza", nombre: "Naturaleza" },
                    { id: "abstracto", nombre: "Abstracto" }
                  ].map(opcion => (
                    <TouchableOpacity key={opcion.id} onPress={() => guardarFondoPublico({ preset: opcion.id, image: "" })} style={{ backgroundColor: fondoPresetPublico === opcion.id && !fondoImagenPublico ? "#0E7490" : "#26364F", borderWidth: 1, borderColor: fondoPresetPublico === opcion.id && !fondoImagenPublico ? "#67E8F9" : "#475569", borderRadius: 7, paddingVertical: 7, paddingHorizontal: 9 }}>
                      <Text style={{ color: "#FFFFFF", fontSize: 9, fontWeight: "800" }}>{opcion.nombre}</Text>
                    </TouchableOpacity>
                  ))}
                </View>
                <View style={{ flexDirection: "row", alignItems: "center", flexWrap: "wrap", gap: 8, marginBottom: 8 }}>
                  <TouchableOpacity onPress={seleccionarImagenFondoPublico} style={{ backgroundColor: "#5B21B6", paddingVertical: 9, paddingHorizontal: 11, borderRadius: 8 }}>
                    <Text style={{ color: "#FFFFFF", fontSize: 10, fontWeight: "800" }}>＋ Cargar imagen propia</Text>
                  </TouchableOpacity>
                  {!!fondoImagenPublico && <TouchableOpacity onPress={() => guardarFondoPublico({ image: "", preset: "negro" })} style={{ backgroundColor: "#7F1D1D", paddingVertical: 9, paddingHorizontal: 11, borderRadius: 8 }}>
                    <Text style={{ color: "#FFFFFF", fontSize: 10, fontWeight: "800" }}>Quitar imagen</Text>
                  </TouchableOpacity>}
                </View>
                <Text style={{ color: "#CBD5E1", fontSize: 9, fontWeight: "800", marginBottom: 4 }}>Oscurecer fondo: {fondoOscurecimientoPublico}%</Text>
                <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 5, marginBottom: 9 }}>
                  {[0, 25, 40, 55, 70, 85].map(valor => (
                    <TouchableOpacity key={valor} onPress={() => guardarFondoPublico({ darkness: valor })} style={{ backgroundColor: fondoOscurecimientoPublico === valor ? "#0E7490" : "#26364F", borderRadius: 6, paddingVertical: 6, paddingHorizontal: 9 }}>
                      <Text style={{ color: "#FFFFFF", fontSize: 9, fontWeight: "800" }}>{valor}%</Text>
                    </TouchableOpacity>
                  ))}
                </View>
                <View style={{ height: 76, borderRadius: 8, overflow: "hidden", justifyContent: "center", alignItems: "center", backgroundColor: estilosFondosPublico[fondoPresetPublico]?.backgroundColor || "#000000", ...(estilosFondosPublico[fondoPresetPublico]?.backgroundImage ? { backgroundImage: estilosFondosPublico[fondoPresetPublico].backgroundImage } : {}) }}>
                  {!!fondoImagenPublico && <Image source={{ uri: fondoImagenPublico }} resizeMode="cover" style={{ position: "absolute", top: 0, right: 0, bottom: 0, left: 0, width: "100%", height: "100%" }} />}
                  <View pointerEvents="none" style={{ position: "absolute", top: 0, right: 0, bottom: 0, left: 0, backgroundColor: `rgba(0,0,0,${fondoOscurecimientoPublico / 100})` }} />
                  <Text style={{ color: "#FFFFFF", fontSize: 15, fontWeight: "800", textAlign: "center", zIndex: 1 }}>Tu amor nunca falla</Text>
                </View>
                <Text style={{ color: "#94A3B8", fontSize: 9, marginTop: 6 }}>Vista previa · La configuración se guarda en este navegador y se envía a la proyección activa.</Text>
                </View>}
              </View>
              <View style={{ flexDirection: "row", justifyContent: "center", flexWrap: "wrap", gap: 8, marginBottom: 10 }}>
                <TouchableOpacity
                  onPress={abrirProyeccion}
                  style={{ backgroundColor: proyeccionAbierta ? "#166534" : "#0E7490", paddingVertical: 9, paddingHorizontal: 13, borderRadius: 8 }}
                >
                  <Text style={{ color: "#FFFFFF", fontWeight: "bold", fontSize: 11 }}>
                    {proyeccionAbierta ? "✓ Sesión de proyección activa" : "↗ Iniciar sesión de proyección"}
                  </Text>
                </TouchableOpacity>
                {!!enlaceProyeccion && (
                  <>
                    <TouchableOpacity
                      onPress={abrirPantallaMusicos}
                      style={{ backgroundColor: "#6D28D9", paddingVertical: 9, paddingHorizontal: 13, borderRadius: 8 }}
                    >
                      <Text style={{ color: "#FFFFFF", fontWeight: "bold", fontSize: 11 }}>↗ Abrir pantalla de músicos · Letras y acordes</Text>
                    </TouchableOpacity>
                    <TouchableOpacity
                      onPress={copiarEnlaceProyeccion}
                      style={{ backgroundColor: "#334155", paddingVertical: 9, paddingHorizontal: 13, borderRadius: 8 }}
                    >
                      <Text style={{ color: "#FFFFFF", fontWeight: "bold", fontSize: 11 }}>Copiar enlace para pantalla de letras</Text>
                    </TouchableOpacity>
                    <TouchableOpacity
                      onPress={copiarEnlacePantallaMusicos}
                      style={{ backgroundColor: "#5B21B6", paddingVertical: 9, paddingHorizontal: 13, borderRadius: 8 }}
                    >
                      <Text style={{ color: "#FFFFFF", fontWeight: "bold", fontSize: 11 }}>Copiar enlace para pantalla de músicos</Text>
                    </TouchableOpacity>
                  </>
                )}
                {proyeccionAbierta && (
                  <TouchableOpacity
                    onPress={cerrarProyeccion}
                    style={{ backgroundColor: "#7F1D1D", paddingVertical: 9, paddingHorizontal: 13, borderRadius: 8 }}
                  >
                    <Text style={{ color: "#FFFFFF", fontWeight: "bold", fontSize: 11 }}>Cerrar proyección</Text>
                  </TouchableOpacity>
                )}
              </View>
              {rolUsuario === "propietario" && (
              <View style={{ backgroundColor: "#0F172A", borderRadius: 10, padding: 12, marginBottom: 10, borderWidth: 1, borderColor: "#334155" }}>
                <TouchableOpacity onPress={() => setPanelMidiAbierto(v => !v)} style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginBottom: panelMidiAbierto ? 9 : 0 }}>
                  <View><Text style={{ color: "#F8FAFC", fontSize: 12, fontWeight: "900" }}>03 · CONTROL MIDI EXPERIMENTAL</Text><Text style={{ color: "#94A3B8", fontSize: 9, marginTop: 3 }}>Solo visible para el perfil propietario</Text></View>
                  <Text style={{ color: "#7DD3FC", fontSize: 18, fontWeight: "900" }}>{panelMidiAbierto ? "−" : "+"}</Text>
                </TouchableOpacity>
                {panelMidiAbierto && <View><Text style={{ color: "#94A3B8", fontSize: 10, marginBottom: 9 }}>Re Pág / Av Pág: diapositivas · ↑/↓: secciones · ←/→: canciones. Puedes asignar pedales MIDI.</Text>
                <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 7, marginBottom: 8 }}>
                  <TouchableOpacity onPress={conectarControlMidi} style={{ backgroundColor: midiConectado ? "#166534" : "#1D4ED8", paddingVertical: 9, paddingHorizontal: 12, borderRadius: 8 }}>
                    <Text style={{ color: "#FFF", fontWeight: "800", fontSize: 10 }}>{midiConectado ? "✓ MIDI disponible" : "Conectar MIDI"}</Text>
                  </TouchableOpacity>
                  {[
                    { key: "diapositivaAnterior", label: "− Diapositiva" },
                    { key: "diapositivaSiguiente", label: "+ Diapositiva" },
                    { key: "seccionAnterior", label: "− Sección" },
                    { key: "seccionSiguiente", label: "+ Sección" },
                    { key: "cancionAnterior", label: "− Canción" },
                    { key: "cancionSiguiente", label: "+ Canción" }
                  ].map(item => (
                    <TouchableOpacity key={item.key} onPress={() => {
                      if (!midiConectado) { setMensajeMidi("Conecta primero el controlador MIDI."); return; }
                      setAccionAprendiendoMidi(item.key);
                      setMensajeMidi("Esperando la pulsación del pedal para: " + item.label);
                    }} style={{ backgroundColor: accionAprendiendoMidi === item.key ? "#B45309" : "#334155", paddingVertical: 9, paddingHorizontal: 10, borderRadius: 8 }}>
                      <Text style={{ color: "#FFF", fontWeight: "800", fontSize: 10 }}>{accionAprendiendoMidi === item.key ? "Pulsa pedal…" : "Asignar " + item.label}</Text>
                    </TouchableOpacity>
                  ))}
                </View>
                <Text style={{ color: "#7DD3FC", fontSize: 10 }}>{mensajeMidi}</Text>
                <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 7, marginTop: 9 }}>
                  <TouchableOpacity onPress={() => ejecutarAccionControl("diapositivaAnterior")} style={{ backgroundColor: "#334155", padding: 9, borderRadius: 8 }}><Text style={{ color: "#FFF", fontSize: 10, fontWeight: "800" }}>← Diapositiva</Text></TouchableOpacity>
                  <TouchableOpacity onPress={() => ejecutarAccionControl("diapositivaSiguiente")} style={{ backgroundColor: "#2563EB", padding: 9, borderRadius: 8 }}><Text style={{ color: "#FFF", fontSize: 10, fontWeight: "800" }}>Diapositiva →</Text></TouchableOpacity>
                  <TouchableOpacity onPress={() => ejecutarAccionControl("seccionAnterior")} style={{ backgroundColor: "#334155", padding: 9, borderRadius: 8 }}><Text style={{ color: "#FFF", fontSize: 10, fontWeight: "800" }}>← Sección</Text></TouchableOpacity>
                  <TouchableOpacity onPress={() => ejecutarAccionControl("seccionSiguiente")} style={{ backgroundColor: "#334155", padding: 9, borderRadius: 8 }}><Text style={{ color: "#FFF", fontSize: 10, fontWeight: "800" }}>Sección →</Text></TouchableOpacity>
                  <TouchableOpacity onPress={() => ejecutarAccionControl("cancionAnterior")} style={{ backgroundColor: "#475569", padding: 9, borderRadius: 8 }}><Text style={{ color: "#FFF", fontSize: 10, fontWeight: "800" }}>← Canción</Text></TouchableOpacity>
                  <TouchableOpacity onPress={() => ejecutarAccionControl("cancionSiguiente")} style={{ backgroundColor: "#2563EB", padding: 9, borderRadius: 8 }}><Text style={{ color: "#FFF", fontSize: 10, fontWeight: "800" }}>Canción →</Text></TouchableOpacity>
                </View>
                </View>}
              </View>
              )}
              {!!mensajeProyeccion && (
                <Text style={{ color: "#7DD3FC", fontSize: 10, textAlign: "center", marginBottom: 10 }}>
                  {mensajeProyeccion}
                </Text>
              )}
              {!!enlaceProyeccion && (
                <Text
                  selectable
                  style={{ color: "#94A3B8", fontSize: 9, textAlign: "center", marginBottom: 10 }}
                >
                  {enlaceProyeccion}
                </Text>
              )}

              <View style={{ backgroundColor: "#0B1730", borderWidth: 1, borderColor: "#334155", borderRadius: 10, padding: 11, marginBottom: 10 }}>
                <TouchableOpacity onPress={() => setPanelControlMusicalAbierto(v => !v)} style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginBottom: panelControlMusicalAbierto ? 10 : 0 }}>
                  <View>
                    <Text style={{ color: "#F8FAFC", fontSize: 12, fontWeight: "900" }}>04 · CONTROL MUSICAL, CLICK Y TEMPO</Text>
                    <Text style={{ color: "#94A3B8", fontSize: 9, marginTop: 3 }}>Nashville, metrónomo, velocidad, compás y acentos</Text>
                  </View>
                  <Text style={{ color: "#7DD3FC", fontSize: 18, fontWeight: "900" }}>{panelControlMusicalAbierto ? "−" : "+"}</Text>
                </TouchableOpacity>
                {panelControlMusicalAbierto && <View>
                <Text style={{ color: "#F8FAFC", fontSize: 11, fontWeight: "900", marginBottom: 9 }}>CONTROL MUSICAL · CANCIÓN ACTUAL</Text>
                <View style={{ flexDirection: "row", flexWrap: "wrap", justifyContent: "center" }}>
                <TouchableOpacity onPress={() => setSemitonosEnVivo(v => v - 1)} style={{ backgroundColor: "#1E293B", padding: 10, borderRadius: 7, margin: 3 }}>
                  <Text style={{ color: "#FFFFFF", fontWeight: "bold" }}>− Tono</Text>
                </TouchableOpacity>
                <TouchableOpacity onPress={() => setSemitonosEnVivo(v => v + 1)} style={{ backgroundColor: "#1E293B", padding: 10, borderRadius: 7, margin: 3 }}>
                  <Text style={{ color: "#FFFFFF", fontWeight: "bold" }}>+ Tono</Text>
                </TouchableOpacity>
                <View style={{ backgroundColor: "#0E7490", borderWidth: 1, borderColor: "#67E8F9", borderRadius: 8, paddingHorizontal: 12, paddingVertical: 8, margin: 3, minWidth: 112, alignItems: "center", justifyContent: "center" }}>
                  <Text style={{ color: "#CFFAFE", fontSize: 9, fontWeight: "900", letterSpacing: 0.6 }}>TONO ACTUAL</Text>
                  <Text style={{ color: "#FFFFFF", fontSize: 19, fontWeight: "900", marginTop: 1 }}>{(() => { const actual = setlistEnVivoActual[indiceCancionEnVivo] || {}; const base = actual.tono || (repertorio.find(r => r.titulo && actual.titulo && obtenerClaveTituloCancion(r.titulo) === obtenerClaveTituloCancion(actual.titulo)) || {}).tono; return base ? transponerTono(base, semitonosEnVivo) : "—"; })()}</Text>
                </View>
                <TouchableOpacity onPress={() => setModoNashvilleEnVivo(v => !v)} style={{ backgroundColor: "#1D4ED8", padding: 10, borderRadius: 7, margin: 3 }}>
                  <Text style={{ color: "#FFFFFF", fontWeight: "bold" }}>{modoNashvilleEnVivo ? "Ver acordes" : "Nashville"}</Text>
                </TouchableOpacity>
                <TouchableOpacity onPress={() => { setSemitonosEnVivo(0); setModoNashvilleEnVivo(false); }} style={{ backgroundColor: "#475569", padding: 10, borderRadius: 7, margin: 3 }}>
                  <Text style={{ color: "#FFFFFF", fontWeight: "bold" }}>Original</Text>
                </TouchableOpacity>
              </View>
              <Text style={{ color: "#F8FAFC", fontSize: 11, fontWeight: "900", marginTop: 12, marginBottom: 7 }}>CLICK Y TEMPO</Text>
              <View style={styles.teleprompterControlsRow}>
                <View style={{ flexDirection: "row", alignItems: "center", gap: 6 }}>
                  <View style={{ width: 8, height: 8, borderRadius: 4, backgroundColor: pulsoActivo ? "#22C55E" : "#64748B" }} />
                  <Text style={{ color: "#FFF", fontSize: 12, fontWeight: "bold" }}>
                    ⚡ {bpmClick} BPM
                  </Text>
                  {cuentaEntrada && (
                    <Text style={{ color: "#FDE68A", fontSize: 11, fontWeight: "900" }}>
                      ENTRADA {cuentaEntrada.actual}/{cuentaEntrada.total}
                    </Text>
                  )}
                </View>

                <View style={{ flexDirection: "row", gap: 5, flexWrap: "wrap" }}>
                  <TouchableOpacity
                    style={[styles.teleprompterActionBtn, { backgroundColor: metronomoActivo ? "#EF4444" : "#22C55E" }]}
                    onPress={alternarMetronomo}
                  >
                    <Text style={{ color: "#FFF", fontWeight: "bold", fontSize: 10 }}>
                      {metronomoActivo ? "⏹️ Detener Click" : "▶️ Iniciar Click"}
                    </Text>
                  </TouchableOpacity>

                </View>
              </View>


                  <View style={{ backgroundColor: "#0F172A", borderRadius: 10, padding: 10, marginTop: 10, gap: 10 }}>
                    <Text style={{ color: "#CBD5E1", fontSize: 11, fontWeight: "900", marginBottom: 2 }}>VELOCIDAD Y PATRÓN DEL CLICK</Text>
                    <>
                      <View style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", flexWrap: "wrap", gap: 8 }}>
                      <Text style={{ color: "#CBD5E1", fontSize: 11, fontWeight: "bold" }}>BPM</Text>
                      <View style={{ flexDirection: "row", alignItems: "center", gap: 10 }}>
                        <TouchableOpacity
                          style={styles.teleprompterActionBtn}
                          onPress={() => setBpmClick(v => Math.max(30, v - 1))}
                        >
                          <Text style={{ color: "#FFF", fontWeight: "bold" }}>−</Text>
                        </TouchableOpacity>
                        <TextInput
                          value={String(bpmClick)}
                          onChangeText={v => {
                            const n = parseInt(v, 10);
                            if (Number.isFinite(n)) setBpmClick(Math.min(300, Math.max(30, n)));
                          }}
                          keyboardType="numeric"
                          selectTextOnFocus
                          style={{ color: "#FFF", backgroundColor: "#1E293B", borderRadius: 6, minWidth: 55, textAlign: "center", padding: 6, fontWeight: "bold" }}
                        />
                        <Text style={{ color: "#94A3B8", fontSize: 10 }}>BPM</Text>
                        <TouchableOpacity
                          style={styles.teleprompterActionBtn}
                          onPress={() => setBpmClick(v => Math.min(300, v + 1))}
                        >
                          <Text style={{ color: "#FFF", fontWeight: "bold" }}>+</Text>
                        </TouchableOpacity>
                      </View>
                    </View>

                    <View style={{ flexDirection: "row", alignItems: "center", flexWrap: "wrap", gap: 6 }}>
                      <Text style={{ color: "#CBD5E1", fontSize: 11, fontWeight: "bold", marginRight: 4 }}>COMPÁS</Text>
                      {["2/4", "3/4", "4/4", "6/8"].map(compas => (
                        <TouchableOpacity
                          key={compas}
                          onPress={() => setCompasClick(compas)}
                          style={{ paddingVertical: 6, paddingHorizontal: 10, borderRadius: 6, backgroundColor: compasClick === compas ? "#0284C7" : "#334155" }}
                        >
                          <Text style={{ color: "#FFF", fontSize: 11, fontWeight: "bold" }}>{compas}</Text>
                        </TouchableOpacity>
                      ))}
                    </View>

                    <View style={{ flexDirection: "row", alignItems: "center", flexWrap: "wrap", gap: 6 }}>
                      <Text style={{ color: "#CBD5E1", fontSize: 11, fontWeight: "bold", marginRight: 4 }}>FIGURA</Text>
                      {[
                        { value: "redonda", symbol: "𝅝", label: "Redonda", detail: "4 pulsos" },
                        { value: "blanca", symbol: "𝅗𝅥", label: "Blanca", detail: "2 pulsos" },
                        { value: "negra", symbol: "♩", label: "Negra", detail: "1 pulso" },
                        { value: "negraPuntillo", symbol: "♩.", label: "Negra con puntillo", detail: "1½ pulsos · 3 en 6/8" },
                        { value: "corchea", symbol: "♪", label: "Corchea", detail: "½ pulso" },
                        { value: "semicorchea", symbol: "𝅘𝅥𝅯", label: "Semicorchea", detail: "¼ pulso" }
                      ].map(figura => (
                        <TouchableOpacity
                          key={figura.value}
                          onPress={() => setFiguraClick(figura.value)}
                          accessibilityRole="button"
                          accessibilityLabel={`${figura.label}, ${figura.detail}`}
                          style={{ paddingVertical: 7, paddingHorizontal: 9, borderRadius: 7, minWidth: 64, alignItems: "center", backgroundColor: figuraClick === figura.value ? "#0369A1" : "#334155", borderWidth: 1, borderColor: figuraClick === figura.value ? "#38BDF8" : "#475569" }}
                        >
                          <Text style={{ color: "#FFF", fontSize: 19, fontWeight: "bold" }}>{figura.symbol}</Text>
                          <Text style={{ color: "#FFF", fontSize: 9, fontWeight: "700" }}>{figura.label}</Text>
                        </TouchableOpacity>
                      ))}
                    </View>

                    <View style={{ flexDirection: "row", alignItems: "center", flexWrap: "wrap", gap: 7 }}>
                      <Text style={{ color: "#CBD5E1", fontSize: 11, fontWeight: "bold", marginRight: 4 }}>ACENTOS</Text>
                      {[{ value: true, label: "Con acentos" }, { value: false, label: "Sin acentos" }].map(opcion => (
                        <TouchableOpacity
                          key={opcion.label}
                          onPress={() => setAcentosClickActivos(opcion.value)}
                          accessibilityRole="button"
                          accessibilityState={{ selected: acentosClickActivos === opcion.value }}
                          style={{ paddingVertical: 7, paddingHorizontal: 11, borderRadius: 7, backgroundColor: acentosClickActivos === opcion.value ? "#0369A1" : "#334155", borderWidth: 1, borderColor: acentosClickActivos === opcion.value ? "#38BDF8" : "#475569" }}
                        >
                          <Text style={{ color: "#FFF", fontSize: 11, fontWeight: "700" }}>{opcion.label}</Text>
                        </TouchableOpacity>
                      ))}
                    </View>

                    <View style={{ flexDirection: "row", alignItems: "center", flexWrap: "wrap", gap: 7 }}>
                      <Text style={{ color: "#CBD5E1", fontSize: 11, fontWeight: "bold" }}>VOLUMEN</Text>
                      <TouchableOpacity style={styles.teleprompterActionBtn} onPress={() => setVolumenClick(v => Math.max(0, v - 10))}>
                        <Text style={{ color: "#FFF" }}>−</Text>
                      </TouchableOpacity>
                      <Text style={{ color: "#FFF", fontSize: 11, minWidth: 38, textAlign: "center" }}>{volumenClick}%</Text>
                      <TouchableOpacity style={styles.teleprompterActionBtn} onPress={() => setVolumenClick(v => Math.min(100, v + 10))}>
                        <Text style={{ color: "#FFF" }}>+</Text>
                      </TouchableOpacity>
                    </View>
                    <View
                      onLayout={e => { anchoBarraVolumenClickRef.current = Math.max(1, e.nativeEvent.layout.width); }}
                      onStartShouldSetResponder={() => true}
                      onMoveShouldSetResponder={() => true}
                      onResponderGrant={e => setVolumenClick(Math.round(Math.max(0, Math.min(100, e.nativeEvent.locationX / anchoBarraVolumenClickRef.current * 100))))}
                      onResponderMove={e => setVolumenClick(Math.round(Math.max(0, Math.min(100, e.nativeEvent.locationX / anchoBarraVolumenClickRef.current * 100))))}
                      style={{ height: 28, justifyContent: "center", paddingHorizontal: 2, marginTop: 5, marginBottom: 8, touchAction: "none" }}
                    >
                      <View style={{ height: 8, borderRadius: 8, backgroundColor: "#26364F", overflow: "hidden" }}>
                        <View style={{ width: volumenClick + "%", height: "100%", backgroundColor: "#38BDF8", borderRadius: 8 }} />
                      </View>
                    </View>

                    <TouchableOpacity
                      onPress={() => setPaneoClick(v => v === -1 ? 0 : -1)}
                      accessibilityRole="switch"
                      accessibilityState={{ checked: paneoClick === -1 }}
                      style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", paddingVertical: 7, borderTopWidth: 1, borderBottomWidth: 1, borderColor: "#334155", marginTop: 3, marginBottom: 5 }}
                    >
                      <Text style={{ color: "#CBD5E1", fontSize: 11, fontWeight: "bold" }}>PAN</Text>
                      <View style={{ width: 58, height: 30, borderRadius: 16, padding: 2, justifyContent: "center", backgroundColor: paneoClick === -1 ? "#0EA5E9" : "#303640", borderWidth: 1, borderColor: paneoClick === -1 ? "#38BDF8" : "#4B5563" }}>
                        <View style={{ width: 24, height: 24, borderRadius: 12, backgroundColor: "#D1D5DB", alignSelf: paneoClick === -1 ? "flex-end" : "flex-start" }} />
                      </View>
                    </TouchableOpacity>

                    <Text style={{ color: "#64748B", fontSize: 10 }}>
                      La figura cambia la frecuencia del click sin modificar el BPM. En 6/8 se conserva la agrupación 3+3; la negra con puntillo marca cada grupo.
                    </Text>
                    {!!errorClick && <Text style={{ color: "#FCA5A5", fontSize: 11 }}>{errorClick}</Text>}
                    </>
                  </View>
                </View>}
              </View>

            {(() => {
              const cancionActual = setlistEnVivoActual[indiceCancionEnVivo] || {};
              const objetoRepo = repertorio.find(r => r.titulo && cancionActual.titulo && obtenerClaveTituloCancion(r.titulo) === obtenerClaveTituloCancion(cancionActual.titulo)) || {};
              const letraBase = objetoRepo.letra || cancionActual.letra || "[INTRO]\\nLetra no disponible en biblioteca.";
              const tonoOriginal = objetoRepo.tono || cancionActual.tono || "C";
              const tonoBaseEvento = cancionActual.tono || tonoOriginal;
              const semitonosTotales = calcularSemitonosEntreTonos(tonoOriginal, tonoBaseEvento) + semitonosEnVivo;
              const tonoActual = transponerTono(tonoBaseEvento, semitonosEnVivo);
              const letraTranspuesta = transponerLetra(letraBase, semitonosTotales);
              const letraVista = modoNashvilleEnVivo ? convertirANashville(letraTranspuesta, tonoActual) : letraTranspuesta;
              const secciones = obtenerSeccionesEnVivo(letraVista);
              const seccionActual = secciones[Math.min(indiceSeccionEnVivo, secciones.length - 1)] || secciones[0];
              const diapositivas = obtenerDiapositivasCancionEnVivo(letraVista);
              const indiceDiapositivaGlobal = Math.max(0, diapositivas.findIndex(slide => slide.indiceSeccion === indiceSeccionEnVivo && slide.indiceDiapositiva === indiceDiapositivaEnVivo));
              const slideActual = diapositivas[indiceDiapositivaGlobal]?.contenido || "";
              return <>
                {rolUsuario === "propietario" && <>
                <TouchableOpacity onPress={() => setMostrarGuiaVocal(v => !v)} accessibilityRole="button" accessibilityState={{ expanded: mostrarGuiaVocal }} style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", backgroundColor: "#111C33", borderRadius: 9, borderWidth: 1, borderColor: "#33466D", paddingHorizontal: 12, paddingVertical: 11, marginTop: 8, marginBottom: 5 }}><Text style={{ color: "#C4B5FD", fontSize: 11, fontWeight: "900" }}>06 · GUÍA VOCAL Y CONTEO DE ENTRADA · EXPERIMENTAL</Text><Text style={{ color: "#7DD3FC", fontSize: 18, fontWeight: "900" }}>{mostrarGuiaVocal ? "−" : "+"}</Text></TouchableOpacity>
                {mostrarGuiaVocal && <View style={{ backgroundColor: "#111C33", borderRadius: 10, borderWidth: 1, borderColor: "#3B4B72", padding: 11, marginTop: 4 }}>
                  <Text style={{ color: "#CBD5E1", fontSize: 10, marginBottom: 8 }}>Al elegir una sección, espera cuatro pulsos al BPM actual. Si hay una guía MP3/WAV, se reproduce durante el conteo; si no, el conteo es silencioso.</Text>
                  <TouchableOpacity
                    onPress={() => setPaneoGuiaVocal(v => v === -100 ? 0 : -100)}
                    accessibilityRole="switch"
                    accessibilityState={{ checked: paneoGuiaVocal === -100 }}
                    style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", paddingVertical: 8, borderTopWidth: 1, borderBottomWidth: 1, borderColor: "#334155", marginBottom: 8 }}
                  >
                    <Text style={{ color: "#E2E8F0", fontSize: 10, fontWeight: "800" }}>PAN</Text>
                    <View style={{ width: 58, height: 30, borderRadius: 16, padding: 2, justifyContent: "center", backgroundColor: paneoGuiaVocal === -100 ? "#0EA5E9" : "#303640", borderWidth: 1, borderColor: paneoGuiaVocal === -100 ? "#38BDF8" : "#4B5563" }}>
                      <View style={{ width: 24, height: 24, borderRadius: 12, backgroundColor: "#D1D5DB", alignSelf: paneoGuiaVocal === -100 ? "flex-end" : "flex-start" }} />
                    </View>
                  </TouchableOpacity>
                  <View style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginTop: 9, marginBottom: 6 }}>
                    <Text style={{ color: "#E2E8F0", fontSize: 10, fontWeight: "800" }}>Volumen de guía vocal</Text>
                    <Text style={{ color: "#7DD3FC", fontSize: 10, fontWeight: "900" }}>{volumenGuiaVocal}%</Text>
                  </View>
                  <View style={{ flexDirection: "row", alignItems: "center", gap: 7, marginBottom: 5 }}>
                    <TouchableOpacity onPress={() => setVolumenGuiaVocal(v => Math.max(0, v - 10))} style={{ backgroundColor: "#26364F", borderRadius: 7, padding: 8 }}><Text style={{ color: "#FFFFFF", fontWeight: "900" }}>−</Text></TouchableOpacity>
                    <View
                      onLayout={e => { anchoBarraVolumenGuiaRef.current = Math.max(1, e.nativeEvent.layout.width); }}
                      onStartShouldSetResponder={() => true}
                      onMoveShouldSetResponder={() => true}
                      onResponderGrant={e => setVolumenGuiaVocal(Math.round(Math.max(0, Math.min(100, e.nativeEvent.locationX / anchoBarraVolumenGuiaRef.current * 100))))}
                      onResponderMove={e => setVolumenGuiaVocal(Math.round(Math.max(0, Math.min(100, e.nativeEvent.locationX / anchoBarraVolumenGuiaRef.current * 100))))}
                      style={{ flex: 1, height: 30, justifyContent: "center", paddingHorizontal: 2, touchAction: "none" }}
                    >
                      <View style={{ height: 8, borderRadius: 8, backgroundColor: "#26364F", overflow: "hidden" }}><View style={{ width: volumenGuiaVocal + "%", height: "100%", backgroundColor: "#38BDF8", borderRadius: 8 }} /></View>
                    </View>
                    <TouchableOpacity onPress={() => setVolumenGuiaVocal(v => Math.min(100, v + 10))} style={{ backgroundColor: "#26364F", borderRadius: 7, padding: 8 }}><Text style={{ color: "#FFFFFF", fontWeight: "900" }}>+</Text></TouchableOpacity>
                    <TouchableOpacity onPress={() => setVolumenGuiaVocal(70)} style={{ backgroundColor: "#334155", borderRadius: 7, padding: 8 }}><Text style={{ color: "#FFFFFF", fontWeight: "900" }}>70%</Text></TouchableOpacity>
                  </View>
                  <Text style={{ color: "#94A3B8", fontSize: 9, textAlign: "center", marginBottom: 8 }}>Activado: izquierda · Desactivado: centro. Independiente del metrónomo.</Text>
                  {secciones.map((seccion, index) => {
                    const cancionGuia = setlistEnVivoActual[indiceCancionEnVivo] || {};
                    const claveGuia = obtenerClaveGuiaVocal(cancionGuia, seccion);
                    const guia = guiasVocalesSecciones[claveGuia];
                    return <View key={`guia-${index}`} style={{ flexDirection: "row", alignItems: "center", gap: 6, paddingVertical: 5, borderTopWidth: index === 0 ? 0 : 1, borderTopColor: "#26364F" }}>
                      <Text style={{ color: "#F8FAFC", fontSize: 10, fontWeight: "900", width: 38 }}>{seccion.abreviatura}</Text>
                      <Text numberOfLines={1} style={{ color: guia ? "#86EFAC" : "#94A3B8", fontSize: 9, flex: 1 }}>{guia?.nombre || "Sin grabación · conteo silencioso"}</Text>
                      <TouchableOpacity onPress={() => cargarGuiaVocalSeccion(seccion)} style={{ backgroundColor: "#4C1D95", borderRadius: 6, paddingVertical: 6, paddingHorizontal: 8 }}><Text style={{ color: "#FFFFFF", fontSize: 9, fontWeight: "800" }}>{guia ? "Reemplazar" : "＋ Audio"}</Text></TouchableOpacity>
                      {!!guia && <TouchableOpacity onPress={() => reproducirGuiaVocal(guia)} style={{ backgroundColor: "#0E7490", borderRadius: 6, paddingVertical: 6, paddingHorizontal: 8 }}><Text style={{ color: "#FFFFFF", fontSize: 9, fontWeight: "800" }}>▶</Text></TouchableOpacity>}
                      {!!guia && <TouchableOpacity onPress={() => eliminarGuiaVocalSeccion(seccion)} style={{ backgroundColor: "#7F1D1D", borderRadius: 6, paddingVertical: 6, paddingHorizontal: 8 }}><Text style={{ color: "#FFFFFF", fontSize: 9, fontWeight: "800" }}>×</Text></TouchableOpacity>}
                    </View>;
                  })}
                  {!!cuentaEntradaSeccion && <Text style={{ color: "#67E8F9", fontSize: 12, fontWeight: "900", textAlign: "center", marginTop: 7 }}>ENTRADA: {cuentaEntradaSeccion.etiqueta.toUpperCase()} · {cuentaEntradaSeccion.restantes}</Text>}
                  <Text style={{ color: "#64748B", fontSize: 9, marginTop: 5 }}>Audios guardados en este navegador para pruebas de Propietario (máximo 1,5 MB por archivo).</Text>
                </View>}
                </>}
                <TouchableOpacity onPress={() => setMostrarSeccionesProyeccion(v => !v)} accessibilityRole="button" accessibilityState={{ expanded: mostrarSeccionesProyeccion }} style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", backgroundColor: "#111C33", borderRadius: 9, borderWidth: 1, borderColor: "#33466D", paddingHorizontal: 12, paddingVertical: 11, marginTop: 14, marginBottom: 5 }}><Text style={{ color: "#F8FAFC", fontSize: 12, fontWeight: "900" }}>07 · SECCIONES Y PROYECCIÓN</Text><Text style={{ color: "#7DD3FC", fontSize: 18, fontWeight: "900" }}>{mostrarSeccionesProyeccion ? "−" : "+"}</Text></TouchableOpacity>
                {mostrarSeccionesProyeccion && <>
                {secciones.length > 1 && <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 8, paddingVertical: 8, paddingHorizontal: 2 }}>
                  {secciones.map((seccion, index) => <TouchableOpacity key={index} onPress={() => seleccionarSeccionConEntrada(index, seccion)} style={{ paddingHorizontal: 15, paddingVertical: 10, borderRadius: 22, backgroundColor: index === indiceSeccionEnVivo ? "#8B78FF" : "#1E293B", borderWidth: 1, borderColor: index === indiceSeccionEnVivo ? "#A99BFF" : "#334155" }}>
                    <Text style={{ color: "#FFFFFF", fontWeight: "900", fontSize: 13 }}>{seccion.abreviatura}</Text>
                  </TouchableOpacity>)}
                </ScrollView>}
                <View style={{ flexDirection: "row", gap: 8, marginTop: 10, marginBottom: 8 }}>
                  <TouchableOpacity onPress={() => setModoPresentacionProyeccion("diapositivas")} style={{ flex: 1, padding: 10, borderRadius: 9, backgroundColor: modoPresentacionProyeccion === "diapositivas" ? "#6D5AE8" : "#1E293B", borderWidth: 1, borderColor: modoPresentacionProyeccion === "diapositivas" ? "#A99BFF" : "#334155" }}>
                    <Text style={{ color: "#FFFFFF", textAlign: "center", fontWeight: "900", fontSize: 11 }}>▣ Diapositivas</Text>
                  </TouchableOpacity>
                  <TouchableOpacity onPress={() => setModoPresentacionProyeccion("desplazamiento")} style={{ flex: 1, padding: 10, borderRadius: 9, backgroundColor: modoPresentacionProyeccion === "desplazamiento" ? "#6D5AE8" : "#1E293B", borderWidth: 1, borderColor: modoPresentacionProyeccion === "desplazamiento" ? "#A99BFF" : "#334155" }}>
                    <Text style={{ color: "#FFFFFF", textAlign: "center", fontWeight: "900", fontSize: 11 }}>↕ Desplazamiento</Text>
                  </TouchableOpacity>
                </View>
                {modoPresentacionProyeccion === "diapositivas" ? (() => {
                  return <View style={[styles.teleprompterLyricsBox, { minHeight: 180, justifyContent: "center", padding: 18 }]}>
                    {seccionActual?.titulo && <Text style={{ color: "#8B78FF", fontSize: 12, fontWeight: "900", marginBottom: 12, textAlign: "center" }}>{seccionActual.titulo}</Text>}
                    <Text style={{ color: "#94A3B8", fontSize: 10, fontWeight: "800", marginBottom: 10, textAlign: "center" }}>DIAPOSITIVA {indiceDiapositivaGlobal + 1} DE {diapositivas.length} · CANCIÓN COMPLETA</Text>
                    <View style={{ flexDirection: "row", gap: 8, marginTop: 2, marginBottom: 16 }}>
                      <TouchableOpacity disabled={indiceDiapositivaGlobal === 0} onPress={() => navegarDiapositivaEnVivo(-1)} style={{ flex: 1, padding: 12, borderRadius: 9, alignItems: "center", backgroundColor: "#334155", opacity: indiceDiapositivaGlobal === 0 ? 0.35 : 1 }}>
                        <Text style={{ color: "#FFFFFF", fontWeight: "900" }}>← Diapositiva anterior</Text>
                      </TouchableOpacity>
                      <TouchableOpacity disabled={indiceDiapositivaGlobal >= diapositivas.length - 1} onPress={() => navegarDiapositivaEnVivo(1)} style={{ flex: 1, padding: 12, borderRadius: 9, alignItems: "center", backgroundColor: "#4F46E5", opacity: indiceDiapositivaGlobal >= diapositivas.length - 1 ? 0.35 : 1 }}>
                        <Text style={{ color: "#FFFFFF", fontWeight: "900" }}>Diapositiva siguiente →</Text>
                      </TouchableOpacity>
                    </View>
                    <Text style={[styles.teleprompterLyricsText, { fontSize: 21, lineHeight: 32, textAlign: "center" }]}>{slideActual}</Text>
                    <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 7, paddingTop: 12 }}>
                      {diapositivas.map((diapositiva, index) => <TouchableOpacity key={index} onPress={() => navegarDiapositivaEnVivo(0, index)} style={{ minWidth: 74, maxWidth: 150, padding: 9, borderRadius: 8, backgroundColor: index === indiceDiapositivaGlobal ? "#6D5AE8" : "#1E293B", borderWidth: 1, borderColor: index === indiceDiapositivaGlobal ? "#A99BFF" : "#334155" }}>
                        <Text numberOfLines={2} style={{ color: "#FFFFFF", fontSize: 10, fontWeight: "800" }}>{index + 1}. {diapositiva.tituloSeccion ? diapositiva.tituloSeccion + " · " : ""}{diapositiva.contenido}</Text>
                      </TouchableOpacity>)}
                    </ScrollView>
                  </View>;
                })() : (
                  <View style={styles.teleprompterLyricsBox}>
                    {secciones.length > 1 && <Text style={{ color: "#8B78FF", fontSize: 13, fontWeight: "900", marginBottom: 10 }}>{seccionActual?.titulo}</Text>}
                    <Text style={styles.teleprompterLyricsText}>{secciones.length > 1 ? (seccionActual?.letra || "") : letraVista}</Text>
                  </View>
                )}
                </>}
              </>;
            })()}
          </View>
          </ScrollView>
        </View>
      ) : (
        <View style={{ flex: 1, flexDirection: esEscritorio ? "row" : "column", width: "100%", height: "100vh", minHeight: "100vh" }}>
          {esEscritorio && (
            <View style={{ width: 264, backgroundColor: t.cardBg, borderRightWidth: 1, borderRightColor: t.border, paddingHorizontal: 18, paddingTop: 28, paddingBottom: 22, shadowColor: "#18213B", shadowOpacity: 0.05, shadowRadius: 18, shadowOffset: { width: 4, height: 0 }, elevation: 2 }}>
              <View style={{ paddingHorizontal: 10, paddingBottom: 26, borderBottomWidth: 1, borderBottomColor: t.border, marginBottom: 24 }}>
                <View style={{ flexDirection: "row", alignItems: "center", gap: 10, marginBottom: 10 }}>
                  <View style={{ width: 38, height: 38, borderRadius: 12, backgroundColor: t.primary, alignItems: "center", justifyContent: "center", shadowColor: t.primary, shadowOpacity: 0.22, shadowRadius: 10, shadowOffset: { width: 0, height: 4 }, elevation: 3 }}>
                    <Text style={{ color: "#FFFFFF", fontSize: 20, fontWeight: "900" }}>S</Text>
                  </View>
                  <View>
                    <Text style={{ color: t.textMain, fontSize: 18, fontWeight: "900", letterSpacing: 0.2 }}>SoundTeam</Text>
                    <Text style={{ color: t.textSub, fontSize: 10, fontWeight: "700", letterSpacing: 1.1 }}>GESTIÓN MUSICAL</Text>
                  </View>
                </View>
                <Text style={{ color: t.textSub, fontSize: 11, marginTop: 3 }} numberOfLines={1}>{sedeActual.nombre}</Text>
              </View>
              <Text style={{ color: t.textSub, fontSize: 10, fontWeight: "800", letterSpacing: 1.5, paddingHorizontal: 10, marginBottom: 10 }}>MENÚ PRINCIPAL</Text>
              {[
                { key: "inicio", label: "Inicio", icon: "⌂" },
                { key: "chat", label: "Chat", icon: "▤" },
                { key: "eventos", label: "Eventos y calendario", icon: "▦" },
                { key: "repertorio", label: "Repertorio", icon: "♫" },
                { key: "ajustes", label: "Ajustes", icon: "⚙" },
              ].map((tab) => {
                const activo = pestana === tab.key;
                return (
                  <TouchableOpacity
                    key={tab.key}
                    onPress={() => { setPestana(tab.key); setCancionSeleccionadaDetalle(null); if (tab.key === "chat") setMostrarDetalleChatMovil(false); }}
                    style={{ flexDirection: "row", alignItems: "center", paddingVertical: 13, paddingHorizontal: 12, borderRadius: 12, marginBottom: 7, backgroundColor: activo ? t.primary : "transparent", borderWidth: 1, borderColor: activo ? t.primary : "transparent", shadowColor: t.primary, shadowOpacity: activo ? 0.18 : 0, shadowRadius: 9, shadowOffset: { width: 0, height: 4 }, elevation: activo ? 2 : 0 }}
                  >
                    <Text style={{ width: 27, color: activo ? "#FFFFFF" : t.textSub, fontSize: 19, fontWeight: "800" }}>{tab.icon}</Text>
                    <Text style={{ color: activo ? "#FFFFFF" : t.textSub, fontSize: 13, fontWeight: activo ? "800" : "600" }}>{tab.label}</Text>
                  </TouchableOpacity>
                );
              })}
              <View style={{ flex: 1 }} />
              <View style={{ backgroundColor: t.bg, borderRadius: 16, borderWidth: 1, borderColor: t.border, padding: 15 }}>
                <Text style={{ color: t.primary, fontSize: 10, fontWeight: "900", letterSpacing: 1.2 }}>TU COMUNIDAD</Text>
                <Text style={{ color: t.textMain, fontSize: 12, fontWeight: "700", marginTop: 7 }} numberOfLines={1}>{usuario}</Text>
                <Text style={{ color: t.textSub, fontSize: 10, marginTop: 4 }}>ROL: {rolUsuario.toUpperCase()}</Text>
              </View>
            </View>
          )}
          <View style={{ flex: 1, minWidth: 0, width: esEscritorio ? undefined : "100%", height: esEscritorio ? "100%" : undefined, position: "relative" }}>
          <View style={[styles.header, esMovil && styles.headerMobile, esTablet && styles.headerTablet, { backgroundColor: t.cardBg, borderBottomColor: t.border }]}>
            <View style={[styles.headerTopRow, anchoVentana < 900 && { flexDirection: "column", alignItems: "stretch", gap: 10 }]}>
              <View style={anchoVentana < 900 ? { width: "100%", minWidth: 0, flexShrink: 1, alignSelf: "stretch" } : { flex: 1, minWidth: 0 }}>
                <Text style={[styles.headerTitle, { color: t.textMain }]}>SoundTeam • {sedeActual.nombre}</Text>
                <Text style={[styles.headerSubtitle, { color: t.textSub }]} numberOfLines={1}>
                  👤 {usuario} • <Text style={{ color: t.primary, fontWeight: "bold" }}>ROL: {rolUsuario.toUpperCase()}</Text>
                </Text>
              </View>
              <View style={[styles.headerActions, anchoVentana < 900 && { width: "100%", flexDirection: "row", flexWrap: "wrap", justifyContent: "flex-start", alignItems: "center", gap: 8 }]}>
                <View style={{ position: "relative", zIndex: 10030 }}>
                  <TouchableOpacity
                    onPress={async () => { const abrir = !mostrarNotificaciones; setMostrarNotificaciones(abrir); if (abrir) { await cargarNotificaciones(); if (actorIntegranteId && organizacionId) { await supabase.rpc("soundteam_marcar_notificaciones_leidas_v1", { p_organizacion_id: organizacionId, p_actor_integrante_id: actorIntegranteId }); setNotificaciones(prev => prev.map(n => ({ ...n, leida_en: n.leida_en || new Date().toISOString() }))); } } }}
                    style={{ backgroundColor: t.cardBg, borderColor: t.primary, borderWidth: 1, borderRadius: 22, paddingHorizontal: 12, paddingVertical: 8, minHeight: 34, flexDirection: "row", alignItems: "center", justifyContent: "center", gap: 5 }}
                    accessibilityRole="button" accessibilityLabel="Abrir notificaciones"
                  >
                    <Text style={{ color: t.textMain, fontSize: 17 }}>🔔</Text>
                    {notificaciones.filter(n => !n.leida_en).length > 0 && <Text style={{ color: "#FFFFFF", backgroundColor: "#DC2626", borderRadius: 9, overflow: "hidden", paddingHorizontal: 5, fontSize: 10, fontWeight: "900" }}>{notificaciones.filter(n => !n.leida_en).length}</Text>}
                  </TouchableOpacity>
                  <Modal visible={mostrarNotificaciones} transparent animationType="none" onRequestClose={() => setMostrarNotificaciones(false)}>
                    <View style={{ flex: 1 }}>
                      <TouchableOpacity activeOpacity={1} onPress={() => setMostrarNotificaciones(false)} style={{ position: "absolute", top: 0, left: 0, right: 0, bottom: 0, backgroundColor: "transparent" }} />
                      <View style={{ position: "absolute", top: esMovil || anchoVentana < 600 ? 112 : 86, right: 16, width: Math.max(0, Math.min(anchoVentana - 32, 370)), maxHeight: Math.min(520, anchoVentana < 600 ? 420 : 520), backgroundColor: t.cardBg, borderColor: t.primary, borderWidth: 1, borderRadius: 15, padding: 12, shadowColor: "#000", shadowOpacity: 0.35, shadowRadius: 15, elevation: 100, zIndex: 100000 }}>

                      <View style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginBottom: 10 }}>
                        <Text style={{ color: t.textMain, fontSize: 15, fontWeight: "900" }}>Notificaciones</Text>
                        <TouchableOpacity onPress={() => setMostrarNotificaciones(false)}><Text style={{ color: t.primary, fontWeight: "900", fontSize: 18 }}>×</Text></TouchableOpacity>
                      </View>
                      <ScrollView>
                        {notificaciones.length === 0 ? <Text style={{ color: t.textSub, fontSize: 12, paddingVertical: 18, textAlign: "center" }}>No tienes notificaciones.</Text> : notificaciones.map(n => (
                          <View key={n.id} style={{ borderTopWidth: 1, borderTopColor: t.border, paddingVertical: 10 }}>
                            <Text style={{ color: t.textMain, fontWeight: "800", fontSize: 12 }}>{n.titulo}</Text>
                            <Text style={{ color: t.textSub, fontSize: 11, lineHeight: 17, marginTop: 3 }}>{n.mensaje}</Text>
                            {n.tipo === "nueva_asignacion" && n.respuesta === "pendiente" ? (
                              <View style={{ flexDirection: "row", gap: 7, marginTop: 8 }}>
                                <TouchableOpacity onPress={() => responderNotificacion(n.id, "aceptado")} style={{ backgroundColor: "#15803D", borderRadius: 7, paddingHorizontal: 10, paddingVertical: 7 }}><Text style={{ color: "#FFFFFF", fontSize: 10, fontWeight: "800" }}>Aceptar</Text></TouchableOpacity>
                                <TouchableOpacity onPress={() => responderNotificacion(n.id, "no_puede_asistir")} style={{ backgroundColor: "#B91C1C", borderRadius: 7, paddingHorizontal: 10, paddingVertical: 7 }}><Text style={{ color: "#FFFFFF", fontSize: 10, fontWeight: "800" }}>No puedo asistir</Text></TouchableOpacity>
                              </View>
                            ) : (
                              <Text style={{ color: n.respuesta === "aceptado" ? "#22C55E" : n.respuesta === "no_puede_asistir" ? "#F87171" : t.textSub, fontSize: 10, fontWeight: "800", marginTop: 5 }}>
                                {n.respuesta === "aceptado" ? "✓ Aceptado" : n.respuesta === "no_puede_asistir" ? "No puede asistir" : "Aviso informativo"}
                              </Text>
                            )}
                          </View>
                        ))}
                      </ScrollView>
                    
                      </View>
                    </View>
                  </Modal>
                </View>
                <TouchableOpacity style={{ backgroundColor: t.bg, borderColor: t.border, borderWidth: 1, paddingVertical: 9, paddingHorizontal: 10, borderRadius: 9, minHeight: 34, justifyContent: "center" }} onPress={volverASeleccionPerfiles}>
                  <Text style={{ color: t.textMain, fontWeight: "700", fontSize: 12 }}>Cambiar perfil</Text>
                </TouchableOpacity>
                <TouchableOpacity style={{ backgroundColor: t.primary, paddingVertical: 9, paddingHorizontal: 12, borderRadius: 9, minHeight: 34, justifyContent: "center" }} onPress={recargarDatosApp}>
                  <Text style={{ color: "#FFFFFF", fontWeight: "700", fontSize: 12 }}>↻ Refrescar</Text>
                </TouchableOpacity>
                <TouchableOpacity style={styles.logoutBtn} onPress={handleLogout}>
                  <Text style={styles.logoutBtnText}>Salir</Text>
                </TouchableOpacity>
              </View>
            </View>

            <View style={{ marginTop: 8 }}>
              {esAdmin && Platform.OS === "web" ? (
                <select
                  value={sedeIdSeleccionada}
                  onChange={(e) => setSedeIdSeleccionada(e.target.value)}
                  style={{
                    backgroundColor: t.bg,
                    color: t.textMain,
                    borderColor: t.border,
                    borderWidth: "1px",
                    borderRadius: "9px",
                    padding: "10px 12px",
                    fontSize: "13px",
                    marginBottom: "8px",
                    width: "100%",
                    outline: "none",
                    cursor: "pointer",
                  }}
                >
                  {SEDES_DISPONIBLES.map((s) => (
                    <option key={s.id} value={s.id} style={{ backgroundColor: t.cardBg, color: t.textMain }}>
                      🏛️ Sede: {s.nombre}
                    </option>
                  ))}
                </select>
              ) : null}

            </View>
          </View>

          <ScrollView style={[styles.content, { flex: 1 }, esMovil && styles.contentMobile, esTablet && styles.contentTablet]} contentContainerStyle={{ paddingBottom: (esMovil || esTablet) ? 110 : 40, alignItems: "center" }}>
            <View style={[styles.mainWrapper, esMovil && styles.mainWrapperMobile, esTablet && styles.mainWrapperTablet]}>
              {pestana === "inicio" && (
                <View style={{ width: "100%" }}>
                  <View style={{ backgroundColor: t.banner, borderColor: t.banner, borderWidth: 1, borderRadius: esMovil ? 19 : 26, padding: esMovil ? 18 : esTablet ? 22 : 28, marginBottom: 18, overflow: "hidden", shadowColor: t.banner, shadowOpacity: 0.18, shadowRadius: 18, shadowOffset: { width: 0, height: 8 }, elevation: 4 }}>
                    <View style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginBottom: esMovil ? 18 : 24, gap: 8 }}>
                      <View style={{ flex: 1 }}>
                        <Text style={{ color: "#DCDFFF", fontSize: 10, fontWeight: "900", letterSpacing: 1.7 }}>SOUNDTEAM · PANEL PRINCIPAL</Text>
                        <Text style={{ color: "#FFFFFF", fontSize: 11, fontWeight: "700", marginTop: 5 }}>{sedeActual.nombre}</Text>
                      </View>
                      <View style={{ backgroundColor: "#FFFFFF20", paddingHorizontal: 11, paddingVertical: 7, borderRadius: 20, borderWidth: 1, borderColor: "#FFFFFF30" }}>
                        <Text style={{ color: "#FFFFFF", fontSize: 9, fontWeight: "900", letterSpacing: 0.5 }}>● SESIÓN ACTIVA</Text>
                      </View>
                    </View>
                    <Text style={{ color: "#FFFFFF", fontSize: esMovil ? 25 : esTablet ? 29 : 34, fontWeight: "900", lineHeight: esMovil ? 31 : 40, marginBottom: 9 }}>Una sola música.{"\n"}Una misma misión.</Text>
                    <Text style={{ color: "#E8EAFE", fontSize: 13, lineHeight: 20, marginBottom: 20, maxWidth: 560 }}>Hola, {usuario}. Este es tu espacio para coordinar al equipo, preparar los servicios y servir con excelencia.</Text>
                    <View style={{ backgroundColor: "#FFFFFF18", borderRadius: 14, padding: esMovil ? 12 : 15, borderLeftWidth: 3, borderLeftColor: "#FFFFFF", borderWidth: 1, borderColor: "#FFFFFF22" }}>
                      <Text style={{ color: "#FFFFFF", fontSize: 10, fontWeight: "900", marginBottom: 6, letterSpacing: 0.8 }}>✨ COLOSENSES 3:23</Text>
                      <Text style={{ color: "#FFFFFF", fontSize: 12, lineHeight: 19, fontStyle: "italic" }}>"Y todo lo que hagan, háganlo de corazón, como para el Señor y no para los hombres."</Text>
                    </View>
                  </View>

                  {esAdminOLider && (
                    <TouchableOpacity onPress={() => setPestana("equipo")} style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.primary, borderWidth: 1, padding: esMovil ? 16 : 20, marginBottom: 18, flexDirection: "row", alignItems: "center", gap: 14 }]}>
                      <View style={{ width: 48, height: 48, borderRadius: 15, backgroundColor: t.primary + "22", alignItems: "center", justifyContent: "center" }}><Text style={{ color: t.primary, fontSize: 25 }}>👥</Text></View>
                      <View style={{ flex: 1 }}><Text style={{ color: t.textMain, fontSize: 16, fontWeight: "900" }}>Equipo</Text><Text style={{ color: t.textSub, fontSize: 11, marginTop: 4 }}>Personas y permisos · {integrantesActivosSeccion.length} integrantes activos</Text></View>
                      <Text style={{ color: t.primary, fontSize: 22, fontWeight: "900" }}>›</Text>
                    </TouchableOpacity>
                  )}

                  <View style={{ flexDirection: "row", gap: esMovil ? 7 : 12, marginBottom: 18 }}>
                    {[
                      { label: "INTEGRANTES ACTIVOS", value: integrantesActivosSeccion.length, icon: "♧", tint: "#5755D9" },
                      { label: "SERVICIOS", value: servicios.length, icon: "▦", tint: "#2563EB" },
                      { label: "CANCIONES", value: repertorio.length, icon: "♫", tint: "#7C3AED" },
                    ].map((dato) => (
                      <View key={dato.label} style={{ flex: 1, minWidth: 0, flexDirection: esMovil ? "column" : "row", alignItems: esMovil ? "flex-start" : "center", justifyContent: esMovil ? "center" : "flex-start", gap: esMovil ? 7 : 12, padding: esMovil ? 11 : 15, minHeight: esMovil ? 91 : 78, borderRadius: 17, borderWidth: 1, borderColor: t.border, backgroundColor: t.cardBg, shadowColor: "#18213B", shadowOpacity: 0.045, shadowRadius: 12, shadowOffset: { width: 0, height: 4 }, elevation: 1 }}>
                        <View style={{ width: esMovil ? 30 : 42, height: esMovil ? 30 : 42, borderRadius: 12, backgroundColor: dato.tint + "18", justifyContent: "center", alignItems: "center" }}>
                          <Text style={{ color: dato.tint, fontSize: esMovil ? 17 : 21, fontWeight: "900" }}>{dato.icon}</Text>
                        </View>
                        <View style={{ minWidth: 0 }}>
                          <Text style={{ color: t.textMain, fontSize: esMovil ? 19 : 22, fontWeight: "900" }}>{dato.value}</Text>
                          <Text numberOfLines={1} style={{ color: t.textSub, fontSize: esMovil ? 8 : 9, fontWeight: "900", letterSpacing: 0.65, marginTop: 2 }}>{dato.label}</Text>
                        </View>
                      </View>
                    ))}
                  </View>

                  <View style={{ flexDirection: esEscritorio ? "row" : "column", alignItems: "stretch", gap: 16 }}>
                    <View style={{ flex: 1, minWidth: 0, gap: 14 }}>
                      <View style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.border, marginBottom: 0, padding: esMovil ? 15 : 20 }]}>
                        <View style={{ flexDirection: "row", justifyContent: "space-between", alignItems: "center", marginBottom: 9, gap: 8 }}>
                          <View style={{ flex: 1 }}>
                            <Text style={{ color: t.primary, fontSize: 9, fontWeight: "900", letterSpacing: 1.2 }}>PRÓXIMOS ENCUENTROS</Text>
                            <Text style={{ color: t.textMain, fontSize: 16, fontWeight: "900", marginTop: 4 }}>Agenda de la sede</Text>
                          </View>
                          <TouchableOpacity onPress={() => setPestana("eventos")} style={{ paddingHorizontal: 10, paddingVertical: 8, borderRadius: 9, backgroundColor: t.primary + "18" }}>
                            <Text style={{ color: t.primary, fontSize: 10, fontWeight: "900" }}>Ver todos ›</Text>
                          </TouchableOpacity>
                        </View>
                        {serviciosProximos.map((serv) => (
                          <TouchableOpacity key={serv.id} onPress={() => setPestana("eventos")} style={{ paddingVertical: 11, borderTopWidth: 1, borderTopColor: t.border }}>
                            <Text style={{ color: t.textMain, fontSize: 12, fontWeight: "900" }}>{serv.titulo || "Servicio"}</Text>
                            <Text style={{ color: t.textSub, fontSize: 10, marginTop: 4 }}>{serv.fecha}</Text>
                          </TouchableOpacity>
                        ))}
                        {serviciosProximos.length === 0 && (
                          <Text style={{ color: t.textSub, fontSize: 11, lineHeight: 17, paddingVertical: 10 }}>Todavía no hay servicios próximos programados.</Text>
                        )}
                      </View>
                    </View>
                  </View>
                </View>
              )}

              {pestana === "chat" && (
                <View style={{ width: "100%" }}>
                  <View style={{ backgroundColor: t.banner, borderRadius: 20, padding: esMovil ? 18 : 24, marginBottom: 16 }}>
                    <Text style={{ color: "#DCE4FF", fontSize: 10, fontWeight: "900", letterSpacing: 1.4 }}>COMUNICACIÓN · SOUNDTEAM</Text>
                    <Text style={{ color: "#FFFFFF", fontSize: esMovil ? 24 : 30, fontWeight: "900", marginTop: 7 }}>Chat por servicio</Text>
                    <Text style={{ color: "#E8EAFE", fontSize: 12, lineHeight: 18, marginTop: 6 }}>Cada conversación es privada para los músicos programados y los responsables autorizados.</Text>
                  </View>
                  <View style={{ flexDirection: esEscritorio ? "row" : "column", gap: 14, alignItems: "stretch" }}>
                    <View style={[styles.card, { display: esMovil && mostrarDetalleChatMovil ? "none" : "flex", width: esEscritorio ? 300 : "100%", backgroundColor: t.cardBg, borderColor: t.border, padding: 14, marginBottom: 0 }]}>
                      <Text style={{ color: t.textMain, fontSize: 15, fontWeight: "900", marginBottom: 10 }}>Tus servicios</Text>
                      {serviciosChatDisponibles.length === 0 ? (
                        <Text style={{ color: t.textSub, fontSize: 12, lineHeight: 18 }}>No tienes servicios asignados con chat disponible.</Text>
                      ) : serviciosChatDisponibles.map(serv => {
                        const activo = String(idServicioChatActivo) === String(serv.id);
                        return (
                          <TouchableOpacity key={serv.id} onPress={() => { setIdServicioChatActivo(serv.id); setMensajesChat([]); setIdMensajeEditando(null); setNuevoMensajeTexto(""); if (esMovil) setMostrarDetalleChatMovil(true); }}
                            style={{ padding: 12, borderRadius: 11, marginBottom: 7, backgroundColor: activo ? t.primary + "18" : t.bg, borderWidth: 1, borderColor: activo ? t.primary : t.border }}>
                            <Text style={{ color: activo ? t.primary : t.textMain, fontSize: 12, fontWeight: "900" }}>{serv.titulo || "Servicio"}</Text>
                            <Text style={{ color: t.textSub, fontSize: 10, marginTop: 4 }}>{serv.fecha}</Text>
                          </TouchableOpacity>
                        );
                      })}
                    </View>
                    <View style={[styles.card, { display: esMovil && !mostrarDetalleChatMovil ? "none" : "flex", flex: 1, minWidth: 0, backgroundColor: t.cardBg, borderColor: t.border, padding: esMovil ? 13 : 18, marginBottom: 0 }]}>
                      {servicioChatActual ? (
                        <>
                          {esMovil && <TouchableOpacity onPress={() => setMostrarDetalleChatMovil(false)} style={{ alignSelf: "flex-start", paddingVertical: 8, paddingHorizontal: 11, borderRadius: 9, backgroundColor: t.bg, borderWidth: 1, borderColor: t.border, marginBottom: 10 }}><Text style={{ color: t.primary, fontSize: 12, fontWeight: "900" }}>‹ Volver a mis chats</Text></TouchableOpacity>}
                          <View style={{ flexDirection: "row", justifyContent: "space-between", alignItems: "center", gap: 8, marginBottom: 12 }}>
                            <View style={{ flex: 1 }}>
                              <Text style={{ color: t.textMain, fontSize: 16, fontWeight: "900" }}>{servicioChatActual.titulo || "Servicio"}</Text>
                              <Text style={{ color: t.textSub, fontSize: 11, marginTop: 3 }}>{servicioChatActual.fecha}</Text>
                            </View>
                            {esAdminOLider && <TouchableOpacity onPress={limpiarHistorialChat} style={{ backgroundColor: "#FEE2E2", paddingHorizontal: 10, paddingVertical: 8, borderRadius: 9 }}><Text style={{ color: "#B91C1C", fontSize: 10, fontWeight: "800" }}>Limpiar chat</Text></TouchableOpacity>}
                          </View>
                          <View style={{ backgroundColor: t.bg, borderRadius: 13, borderWidth: 1, borderColor: t.border, padding: 10, minHeight: 260, maxHeight: 430, marginBottom: 11 }}>
                            <ScrollView>
                              {mensajesChat.length === 0 ? <Text style={{ color: t.textSub, textAlign: "center", marginTop: 24, fontSize: 12 }}>Aún no hay mensajes. Inicia la conversación del servicio.</Text> : mensajesChat.map((m, i) => {
                                const esMio = m.es_mio === true;
                                return <View key={m.id || i} style={{ marginBottom: 9, padding: 11, borderRadius: 11, backgroundColor: esMio ? t.primary + "18" : t.cardBg, borderWidth: 1, borderColor: t.border }}>
                                  <View style={{ flexDirection: "row", justifyContent: "space-between", gap: 8, marginBottom: 4 }}>
                                    <Text style={{ color: t.primary, fontWeight: "800", fontSize: 11, flex: 1 }}>{m.autor}{m.editado ? " · editado" : ""}</Text>
                                    <View style={{ flexDirection: "row", gap: 7, alignItems: "center" }}>
                                      <Text style={{ color: t.textSub, fontSize: 10 }}>{m.hora}</Text>
                                      {esMio && <TouchableOpacity onPress={() => { setIdMensajeEditando(m.id); setNuevoMensajeTexto(m.texto); }}><Text style={{ color: t.primary, fontSize: 10, fontWeight: "800" }}>Editar</Text></TouchableOpacity>}
                                    </View>
                                  </View>
                                  <Text style={{ color: t.textMain, fontSize: 13, lineHeight: 19 }}>{m.texto}</Text>
                                </View>;
                              })}
                            </ScrollView>
                          </View>
                          <View style={{ flexDirection: "row", gap: 8, alignItems: "center" }}>
                            <TextInput style={[styles.loginInput, { flex: 1, minWidth: 0, backgroundColor: t.bg, borderColor: t.border, color: t.textMain, marginBottom: 0, paddingHorizontal: 12, paddingVertical: 10, fontSize: 13, borderRadius: 10, minHeight: 46 }]}
                              placeholder="Escribe un mensaje..." placeholderTextColor={t.textSub} value={nuevoMensajeTexto} onChangeText={setNuevoMensajeTexto} />
                            <TouchableOpacity style={[styles.loginButton, { backgroundColor: t.primary, paddingHorizontal: 16, minHeight: 46, justifyContent: "center" }]} onPress={enviarOActualizarMensajeChat}><Text style={styles.loginButtonText}>{idMensajeEditando !== null ? "Guardar" : "Enviar"}</Text></TouchableOpacity>
                          </View>
                          {idMensajeEditando !== null && <TouchableOpacity onPress={() => { setIdMensajeEditando(null); setNuevoMensajeTexto(""); }} style={{ alignSelf: "flex-start", marginTop: 8 }}><Text style={{ color: t.textSub, fontSize: 11 }}>Cancelar edición</Text></TouchableOpacity>}
                        </>
                      ) : <Text style={{ color: t.textSub, fontSize: 12 }}>Selecciona un servicio para abrir su chat.</Text>}
                    </View>
                  </View>
                </View>
              )}

              {pestana === "eventos" && (
                <>
                  <View style={{ width: "100%", backgroundColor: t.banner, borderRadius: 22, padding: esMovil ? 17 : 24, marginBottom: 18, overflow: "hidden" }}>
                    <Text style={{ color: "#DCDFFF", fontSize: 10, fontWeight: "900", letterSpacing: 1.8 }}>PLANIFICACIÓN · {sedeActual.nombre.toUpperCase()}</Text>
                    <Text style={{ color: "#FFFFFF", fontSize: esMovil ? 23 : 29, fontWeight: "900", marginTop: 8 }}>Eventos y servicios</Text>
                    <Text style={{ color: "#E8EAFE", fontSize: 12, lineHeight: 19, marginTop: 6, maxWidth: 520 }}>Organiza cada encuentro, coordina al equipo y prepara el setlist desde un solo lugar.</Text>
                    <View style={{ flexDirection: "row", gap: 9, marginTop: 18 }}>
                      <View style={{ flex: 1, backgroundColor: "#FFFFFF20", borderRadius: 13, padding: 12 }}>
                        <Text style={{ color: "#FFFFFF", fontSize: 22, fontWeight: "900" }}>{servicios.length}</Text>
                        <Text style={{ color: "#E8EAFE", fontSize: 9, fontWeight: "800", letterSpacing: 0.7 }}>SERVICIOS</Text>
                      </View>
                      <View style={{ flex: 1, backgroundColor: "#FFFFFF20", borderRadius: 13, padding: 12 }}>
                        <Text style={{ color: "#FFFFFF", fontSize: 22, fontWeight: "900" }}>{serviciosProximos.length}</Text>
                        <Text style={{ color: "#E8EAFE", fontSize: 9, fontWeight: "800", letterSpacing: 0.7 }}>PRÓXIMOS</Text>
                      </View>
                      <View style={{ flex: 1, backgroundColor: "#FFFFFF20", borderRadius: 13, padding: 12 }}>
                        <Text style={{ color: "#FFFFFF", fontSize: 22, fontWeight: "900" }}>{serviciosDelDia.length}</Text>
                        <Text style={{ color: "#E8EAFE", fontSize: 9, fontWeight: "800", letterSpacing: 0.7 }}>DEL DÍA</Text>
                      </View>
                    </View>
                  </View>
                  <View style={{ flexDirection: "row", justifyContent: "space-between", alignItems: "center", marginBottom: 10, gap: 10 }}>
                    <TouchableOpacity
                      onPress={() => setMostrarCalendarioEventos(v => !v)}
                      accessibilityRole="button"
                      accessibilityState={{ expanded: mostrarCalendarioEventos }}
                      style={{ flex: 1, flexDirection: "row", alignItems: "center", justifyContent: "space-between", paddingVertical: 5, paddingRight: 10 }}
                    >
                      <View style={{ flex: 1 }}>
                        <Text style={{ color: t.textMain, fontSize: 17, fontWeight: "900" }}>Calendario de actividades</Text>
                        <Text style={{ color: t.textSub, fontSize: 11, marginTop: 3 }}>{diaSeleccionado} de {mesSeleccionadoObj.nombre} · Toca para {mostrarCalendarioEventos ? "ocultar" : "seleccionar fecha"}</Text>
                      </View>
                      <Text style={{ color: "#7DD3FC", fontSize: 21, fontWeight: "900", paddingHorizontal: 5 }}>{mostrarCalendarioEventos ? "−" : "+"}</Text>
                    </TouchableOpacity>
                    {mostrarCalendarioEventos && esAdminOLider && (
                      <TouchableOpacity
                        style={{ backgroundColor: t.primary, paddingHorizontal: 13, paddingVertical: 11, borderRadius: 11, flexDirection: "row", alignItems: "center", gap: 5 }}
                        onPress={() => {
                          setIdServicioEditando(null);
                          setNombreEvento(esDomingoSeleccionado ? "Culto Dominical" : "Culto");
                          setObservaciones("");
                          setSetlistActivo([]);
                          setCuposCorosEditando("3");
                          setOrdenBloquesEditando("lenta-rapida");
                          setModalProgramarVisible(true);
                        }}
                      >
                        <Text style={{ color: "#FFFFFF", fontSize: 17, fontWeight: "900" }}>+</Text>
                        <Text style={{ color: "#FFFFFF", fontSize: 11, fontWeight: "800" }}>Programar</Text>
                      </TouchableOpacity>
                    )}
                  </View>
                  {mostrarCalendarioEventos && <>
                  <View style={styles.monthsRow}>
                    {listaMesesDinamicos.map((itemMes) => {
                      const esSeleccionado = mesSeleccionadoObj.key === itemMes.key;
                      return (
                        <TouchableOpacity
                          key={itemMes.key}
                          style={[styles.monthTab, { backgroundColor: t.cardBg, borderColor: t.border }, esSeleccionado && { backgroundColor: t.primary, borderColor: t.primary }]}
                          onPress={() => { setMesSeleccionadoObj(itemMes); setDiaSeleccionado(1); }}
                        >
                          <Text style={[styles.monthText, { color: t.textSub }, esSeleccionado && styles.monthTextActive]}>
                            {itemMes.nombre} {itemMes.year}
                          </Text>
                        </TouchableOpacity>
                      );
                    })}
                  </View>

                  <View style={[styles.calendarCard, { backgroundColor: t.cardBg, borderColor: t.border, borderRadius: 20, padding: esMovil ? 13 : 20, borderWidth: 1, shadowColor: "#18213B", shadowOpacity: 0.04, shadowRadius: 14, shadowOffset: { width: 0, height: 5 }, elevation: 1 }]}>
                    <View style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginBottom: 15 }}>
                      <View>
                        <Text style={{ color: t.textSub, fontSize: 9, fontWeight: "900", letterSpacing: 1.2 }}>VISTA MENSUAL</Text>
                        <Text style={[styles.calendarHeaderTitle, { color: t.textMain, marginTop: 3 }]}>
                          {mesSeleccionadoObj.nombre} {mesSeleccionadoObj.year}
                        </Text>
                      </View>
                      <View style={{ backgroundColor: t.primary + "16", paddingHorizontal: 11, paddingVertical: 7, borderRadius: 9 }}>
                        <Text style={{ color: t.primary, fontSize: 10, fontWeight: "800" }}>{servicios.length} programados</Text>
                      </View>
                    </View>

                    <View style={styles.weekHeaderRow}>
                      {["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"].map((dSem, idx) => (
                        <Text key={idx} style={[styles.weekHeaderText, { color: t.textSub }]}>{dSem}</Text>
                      ))}
                    </View>

                    <View style={styles.daysGrid}>
                      {obtenerDiasDelMesDinamico(mesSeleccionadoObj.mesIndex, mesSeleccionadoObj.year).map((item, index) => {
                        if (item.vacio) { return <View key={item.id} style={styles.dayCellEmpty} />; }
                        const esSeleccionado = diaSeleccionado === item.diaNum;
                        return (
                          <TouchableOpacity
                            key={index}
                            style={[styles.dayCell, { backgroundColor: t.bg, borderColor: t.border }, esSeleccionado && { backgroundColor: t.selectedDay, borderColor: t.selectedDay }]}
                            onPress={() => { setDiaSeleccionado(item.diaNum); }}
                          >
                            <Text style={[styles.dayText, { color: t.textMain }, esSeleccionado && styles.dayTextSelected]}>
                              {item.diaNum}
                            </Text>
                            {item.postulado && <View style={{ position: "absolute", top: 1, right: 1, backgroundColor: "#22C55E", width: 6, height: 6, borderRadius: 3 }} />}
                          </TouchableOpacity>
                        );
                      })}
                    </View>
                  </View>
                  </>}

                  <View style={{ flexDirection: "row", justifyContent: "space-between", alignItems: "center", marginTop: 22, marginBottom: 12, gap: 8 }}>
                    <View style={{ flex: 1 }}>
                      <Text style={{ color: t.textMain, fontSize: 18, fontWeight: "900" }}>Servicios del día</Text>
                      <Text style={{ color: t.textSub, fontSize: 11, marginTop: 3 }}>{diaSeleccionado} de {mesSeleccionadoObj.nombre} · {sedeActual.nombre}</Text>
                    </View>
                    <View style={{ backgroundColor: t.primary + "16", borderRadius: 10, paddingHorizontal: 12, paddingVertical: 8 }}>
                      <Text style={{ color: t.primary, fontSize: 12, fontWeight: "900" }}>{serviciosDelDia.length} {serviciosDelDia.length === 1 ? "servicio" : "servicios"}</Text>
                    </View>
                  </View>

                  {modalProgramarVisible && (
                    <View style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.primary, borderWidth: 2 }]}>
                      <Text style={[styles.cardTitle, { color: t.textMain, fontSize: 17, marginBottom: 12 }]}>
                        {idServicioEditando !== null ? "✏️ Modificar Servicio" : "➕ Nuevo Servicio"} en {sedeActual.nombre}
                      </Text>

                      <Text style={[styles.inputLabel, { color: t.textMain }]}>Nombre del evento</Text>
                      <TextInput
                        style={[styles.loginInput, { backgroundColor: t.bg, borderColor: t.border, color: t.textMain, opacity: esVozPrincipalEditando ? 0.65 : 1 }]}
                        placeholder="Ej. Culto Dominical"
                        placeholderTextColor={t.textSub}
                        value={nombreEvento}
                        onChangeText={setNombreEvento}
                        editable={!tienePermisoMusicalEditando}
                      />

                      <Text style={[styles.inputLabel, { color: t.textMain }]}>Observaciones</Text>
                      <TextInput
                        style={[styles.loginInput, { backgroundColor: t.bg, borderColor: t.border, color: t.textMain }]}
                        placeholder="Ej. Prueba a las 8:00 AM"
                        placeholderTextColor={t.textSub}
                        value={observaciones}
                        onChangeText={setObservaciones}
                      />

                      
                       <Text style={[styles.inputLabel, { color: t.textMain, fontWeight: "bold", marginTop: 8 }]}>Organización del Setlist</Text>
                       {(puedeEditarOrganizacionEditando) && (
                         <View style={{ backgroundColor: t.bg, borderColor: t.border, borderWidth: 1, borderRadius: 9, padding: 10, marginBottom: 10 }}>
                           {esAdminOLider && (
                             <>
                               <Text style={{ color: t.textMain, fontSize: 12, fontWeight: "bold", marginBottom: 5 }}>Cupos para voces de coro</Text>
                               <TextInput
                                 style={[styles.loginInput, { backgroundColor: t.cardBg, borderColor: t.border, color: t.textMain, marginBottom: 10 }]}
                                 value={cuposCorosEditando}
                                 onChangeText={(v) => setCuposCorosEditando(v.replace(/[^0-9]/g, ""))}
                                 keyboardType="numeric"
                                 placeholder="Cantidad de cupos"
                                 placeholderTextColor={t.textSub}
                               />
                             </>
                           )}
                           <Text style={{ color: t.textMain, fontSize: 12, fontWeight: "bold", marginBottom: 6 }}>Orden de bloques del setlist</Text>
                           <View style={{ flexDirection: "row", gap: 8 }}>
                             <TouchableOpacity
                               style={{ flex: 1, padding: 9, borderRadius: 7, backgroundColor: ordenBloquesEditando === "lenta-rapida" ? t.primary : t.cardBg, borderWidth: 1, borderColor: t.border }}
                               onPress={() => setOrdenBloquesEditando("lenta-rapida")}
                             >
                               <Text style={{ color: ordenBloquesEditando === "lenta-rapida" ? "#FFFFFF" : t.textMain, textAlign: "center", fontSize: 11, fontWeight: "bold" }}>🕯️ Lentas primero</Text>
                             </TouchableOpacity>
                             <TouchableOpacity
                               style={{ flex: 1, padding: 9, borderRadius: 7, backgroundColor: ordenBloquesEditando === "rapida-lenta" ? t.primary : t.cardBg, borderWidth: 1, borderColor: t.border }}
                               onPress={() => setOrdenBloquesEditando("rapida-lenta")}
                             >
                               <Text style={{ color: ordenBloquesEditando === "rapida-lenta" ? "#FFFFFF" : t.textMain, textAlign: "center", fontSize: 11, fontWeight: "bold" }}>⚡ Rápidas primero</Text>
                             </TouchableOpacity>
                           </View>
                         </View>
                       )}
                       <Text style={[styles.inputLabel, { color: t.textSub, fontSize: 12, marginBottom: 4 }]}>Setlist Activo ({setlistActivo.length}):</Text>

                       {setlistActivo.length === 0 ? (
                         <Text style={{ color: t.textSub, fontSize: 12, fontStyle: "italic", marginBottom: 10 }}>No hay canciones en el setlist.</Text>
                       ) : (
                         setlistActivo.map((cancion, index) => (
                           <View key={cancion.id || index} style={{ flexDirection: "row", flexWrap: "wrap", alignItems: "center", gap: 6, padding: 8, borderRadius: 8, borderWidth: 1, borderColor: t.border, backgroundColor: t.bg, marginBottom: 6 }}>
                             <Text style={{ color: t.textMain, fontSize: 13, fontWeight: "bold", flex: 1, minWidth: 110 }}>{index + 1}. {cancion.titulo}</Text>
                             <Text style={{ color: t.textSub, fontSize: 11 }}>T:</Text>
                             <TextInput
                               style={{ backgroundColor: t.cardBg, color: t.textMain, borderWidth: 1, borderColor: t.border, borderRadius: 4, width: 38, height: 32, textAlign: "center", fontSize: 12 }}
                               value={String(cancion.tono || "C")}
                               onChangeText={(valor) => setSetlistActivo(actual => actual.map((item, i) => i === index ? { ...item, tono: valor } : item))}
                             />
                             <Text style={{ color: t.textSub, fontSize: 11 }}>BPM:</Text>
                             <TextInput
                               style={{ backgroundColor: t.cardBg, color: t.textMain, borderWidth: 1, borderColor: t.border, borderRadius: 4, width: 46, height: 32, textAlign: "center", fontSize: 12 }}
                               value={String(cancion.bpm || "120")}
                               keyboardType="numeric"
                               onChangeText={(valor) => setSetlistActivo(actual => actual.map((item, i) => i === index ? { ...item, bpm: valor } : item))}
                             />
                             <TouchableOpacity style={[styles.smallButton, { backgroundColor: t.cardBg, borderColor: t.border }]} onPress={() => moverCancionArriba(index)}>
                               <Text style={[styles.smallButtonText, { color: t.primary }]}>▲</Text>
                             </TouchableOpacity>
                             <TouchableOpacity style={[styles.smallButton, { backgroundColor: t.cardBg, borderColor: t.border }]} onPress={() => moverCancionAbajo(index)}>
                               <Text style={[styles.smallButtonText, { color: t.primary }]}>▼</Text>
                             </TouchableOpacity>
                             <TouchableOpacity
                               style={{ backgroundColor: "#EF4444", width: 30, height: 30, borderRadius: 6, justifyContent: "center", alignItems: "center" }}
                               onPress={() => setSetlistActivo(actual => actual.filter((_, i) => i !== index))}
                             >
                               <Text style={{ color: "#FFF", fontSize: 11, fontWeight: "bold" }}>X</Text>
                             </TouchableOpacity>
                           </View>
                         ))
                       )}

                       {(() => {
                         const titulos = setlistActivo.map(c => obtenerClaveTituloCancion(c.titulo));
                         const disponibles = repertorio
                           .filter(c => c.titulo && !titulos.includes(obtenerClaveTituloCancion(c.titulo)))
                           .sort((a, b) => a.titulo.localeCompare(b.titulo));

                         const lentas = disponibles.filter(c => (c.tipoSet || "").toLowerCase() === "lenta");
                         const rapidas = disponibles.filter(c => (c.tipoSet || "").toLowerCase() === "rapida");

                         const agregarCancion = (seleccion, lista, limpiar) => {
                           let titulo = seleccion;
                           if (!titulo && lista.length > 0) titulo = lista[0].titulo;
                           if (!titulo) {
                             alert("Selecciona una canción disponible.");
                             return;
                           }
                           if (titulos.includes(obtenerClaveTituloCancion(titulo))) {
                             alert("Esa canción ya está en el setlist.");
                             return;
                           }
                           const claveTitulo = obtenerClaveTituloCancion(titulo);
                            const existente = repertorio.find(c => c.titulo && obtenerClaveTituloCancion(c.titulo) === claveTitulo);
                           setSetlistActivo(actual => [...actual, {
                             id: existente ? existente.id : undefined,
                             titulo: existente ? existente.titulo : titulo.trim(),
                             tono: existente ? existente.tono : "C",
                             bpm: existente ? (existente.bpm || "120") : "120",
                             compas: existente ? (existente.compas || "4/4") : "4/4",
                             tipoSet: existente ? (existente.tipoSet || "lenta") : (lista === lentas ? "lenta" : "rapida")
                           }]);
                           limpiar("");
                         };

                         const estiloSelector = {
                           flex: 1, minWidth: 0, backgroundColor: t.cardBg,
                           color: t.textMain, borderColor: t.border,
                           borderWidth: "1px", borderRadius: "8px",
                           padding: "8px", fontSize: "13px"
                         };

                         return (
                           <View style={{ marginTop: 10, gap: 10 }}>
                             <View style={{ backgroundColor: t.bg, padding: 10, borderRadius: 8, borderWidth: 1, borderColor: t.border }}>
                               <Text style={[styles.inputLabel, { color: t.textMain, fontWeight: "bold", marginBottom: 6 }]}>🕯️ Set Lentas:</Text>
                               {lentas.length === 0 ? (
                                 <Text style={{ color: t.textSub, fontSize: 12, fontStyle: "italic" }}>No hay canciones lentas disponibles en esta sede.</Text>
                               ) : (
                                 <View style={{ flexDirection: "row", gap: 8, alignItems: "center" }}>
                                   {Platform.OS === "web" ? (
                                     <select value={cancionLentaSeleccionada} onChange={e => setCancionLentaSeleccionada(e.target.value)} style={estiloSelector}>
                                       <option value="">-- Selecciona canción lenta --</option>
                                       {lentas.map(c => <option key={c.id} value={c.titulo}>{c.titulo} ({c.tono} • {c.bpm || "120"} BPM)</option>)}
                                     </select>
                                   ) : (
                                     <TextInput
                                       style={[styles.loginInput, { flex: 1, backgroundColor: t.cardBg, borderColor: t.border, color: t.textMain, marginBottom: 0 }]}
                                       placeholder="Canción lenta..."
                                       placeholderTextColor={t.textSub}
                                       value={cancionLentaSeleccionada}
                                       onChangeText={setCancionLentaSeleccionada}
                                     />
                                   )}
                                   <TouchableOpacity style={[styles.loginButton, { backgroundColor: t.primary, paddingVertical: 8, paddingHorizontal: 12 }]} onPress={() => agregarCancion(cancionLentaSeleccionada, lentas, setCancionLentaSeleccionada)}>
                                     <Text style={[styles.loginButtonText, { fontSize: 12 }]}>+ Agregar</Text>
                                   </TouchableOpacity>
                                 </View>
                               )}
                             </View>

                             <View style={{ backgroundColor: t.bg, padding: 10, borderRadius: 8, borderWidth: 1, borderColor: t.border }}>
                               <Text style={[styles.inputLabel, { color: t.textMain, fontWeight: "bold", marginBottom: 6 }]}>⚡ Set Rápidas:</Text>
                               {rapidas.length === 0 ? (
                                 <Text style={{ color: t.textSub, fontSize: 12, fontStyle: "italic" }}>No hay canciones rápidas disponibles en esta sede.</Text>
                               ) : (
                                 <View style={{ flexDirection: "row", gap: 8, alignItems: "center" }}>
                                   {Platform.OS === "web" ? (
                                     <select value={cancionRapidaSeleccionada} onChange={e => setCancionRapidaSeleccionada(e.target.value)} style={estiloSelector}>
                                       <option value="">-- Selecciona canción rápida --</option>
                                       {rapidas.map(c => <option key={c.id} value={c.titulo}>{c.titulo} ({c.tono} • {c.bpm || "120"} BPM)</option>)}
                                     </select>
                                   ) : (
                                     <TextInput
                                       style={[styles.loginInput, { flex: 1, backgroundColor: t.cardBg, borderColor: t.border, color: t.textMain, marginBottom: 0 }]}
                                       placeholder="Canción rápida..."
                                       placeholderTextColor={t.textSub}
                                       value={cancionRapidaSeleccionada}
                                       onChangeText={setCancionRapidaSeleccionada}
                                     />
                                   )}
                                   <TouchableOpacity style={[styles.loginButton, { backgroundColor: t.primary, paddingVertical: 8, paddingHorizontal: 12 }]} onPress={() => agregarCancion(cancionRapidaSeleccionada, rapidas, setCancionRapidaSeleccionada)}>
                                     <Text style={[styles.loginButtonText, { fontSize: 12 }]}>+ Agregar</Text>
                                   </TouchableOpacity>
                                 </View>
                               )}
                             </View>
                           </View>
                         );
                       })()}

<View style={{ flexDirection: "row", gap: 8, marginTop: 14 }}>
                        <TouchableOpacity
                          style={[styles.loginButton, { flex: 1, backgroundColor: t.primary, padding: 12 }]}
                          onPress={async () => {
                            if (nombreEvento.trim() !== "") {
                              const nuevoServicioObj = {
                                fecha: fechaActualClave,
                                titulo: nombreEvento,
                                observaciones: observaciones || "Sin observaciones",
                                setlist: setlistActivo,
                                voces: { principal: "Sin asignar", coros: "Sin asignar" },
                                instrumentos: { piano: "Sin asignar", guitarra: "Sin asignar", bajo: "Sin asignar", bateria: "Sin asignar" },
                                sede_id: sedeIdSeleccionada,
                                cupos_coros: Math.max(1, parseInt(cuposCorosEditando, 10) || 3),
                                orden_bloques_setlist: ordenBloquesEditando,
                              };
                              if (!organizacionId || !actorIntegranteId) {
                                alert("No hay una organización y perfil activos.");
                                return;
                              }
                              if (idServicioEditando !== null) {
                                if (!tienePermisoMusicalEditando && !esAdminOLider) {
                                  alert("No tienes permiso para modificar este servicio.");
                                  return;
                                }
                                if (esAdminOLider) {
                                  const { error: errorDatosServicio } = await supabase.rpc("soundteam_actualizar_datos_servicio_v2", {
                                    p_servicio_id: Number(idServicioEditando),
                                    p_actor_integrante_id: actorIntegranteId,
                                    p_titulo: nombreEvento.trim(),
                                    p_cupos_coros: Math.max(1, parseInt(cuposCorosEditando, 10) || 3),
                                  });
                                  if (errorDatosServicio) { alert(`No se pudo actualizar el servicio: ${errorDatosServicio.message}`); return; }
                                }
                                const { error: errorSetlist } = await supabase.rpc("soundteam_actualizar_setlist_servicio_v2", {
                                  p_servicio_id: Number(idServicioEditando),
                                  p_actor_integrante_id: actorIntegranteId,
                                  p_observaciones: observaciones,
                                  p_setlist: setlistActivo,
                                });
                                if (errorSetlist) { alert(`No se pudo actualizar el setlist: ${errorSetlist.message}`); return; }
                                const { error: errorOrden } = await supabase.rpc("soundteam_actualizar_orden_bloques_servicio_v2", {
                                  p_servicio_id: Number(idServicioEditando),
                                  p_actor_integrante_id: actorIntegranteId,
                                  p_orden: ordenBloquesEditando,
                                });
                                if (errorOrden) { alert(`El setlist se guardó, pero no se pudo guardar el orden: ${errorOrden.message}`); return; }
                              } else {
                                if (!esAdminOLider) {
                                  alert("No tienes permiso para crear servicios.");
                                  return;
                                }
                                const { error: errorCrear } = await supabase.rpc("soundteam_crear_servicio_v2", {
                                  p_organizacion_id: organizacionId,
                                  p_actor_integrante_id: actorIntegranteId,
                                  p_sede_clave: sedeIdSeleccionada,
                                  p_fecha: fechaActualClave,
                                  p_titulo: nombreEvento.trim(),
                                  p_observaciones: observaciones,
                                  p_setlist: setlistActivo,
                                  p_cupos_coros: Math.max(1, parseInt(cuposCorosEditando, 10) || 3),
                                  p_orden_bloques: ordenBloquesEditando,
                                });
                                if (errorCrear) { alert(`No se pudo crear el servicio: ${errorCrear.message}`); return; }
                              }
                              await cargarServiciosSupabase();
                              setModalProgramarVisible(false);
                              setIdServicioEditando(null);
                            } else { alert("⚠️ Ingresa el nombre del evento."); }
                          }}
                        >
                          <Text style={[styles.loginButtonText, { fontSize: 14 }]}>Guardar Servicio</Text>
                        </TouchableOpacity>
                        <TouchableOpacity
                          style={[styles.loginButton, { flex: 1, backgroundColor: "#EF4444", padding: 12 }]}
                          onPress={() => { setModalProgramarVisible(false); setIdServicioEditando(null); }}
                        >
                          <Text style={[styles.loginButtonText, { fontSize: 14 }]}>Cancelar</Text>
                        </TouchableOpacity>
                      </View>
                    </View>
                  )}

                  {modalPostularVisible && (
                    <View style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.selectedDay, borderWidth: 2 }]}>
                      <Text style={[styles.cardTitle, { color: t.textMain, fontSize: 17, marginBottom: 6 }]}>✨ Selecciona tu Rol</Text>
                      {[
                        { key: "vozPrincipal", label: "🎤 Voz Principal" },
                        { key: "coros", label: "👥 Coros" },
                        { key: "piano", label: "🎹 Piano" },
                        { key: "guitarra", label: "🎸 Guitarra" },
                        { key: "bajo", label: "🎸 Bajo" },
                        { key: "bateria", label: "🥁 Batería" },
                      ].map((rolObj) => (
                        <TouchableOpacity
                          key={rolObj.key}
                          style={[styles.postulateRoleOption, { backgroundColor: t.bg, borderColor: t.border }]}
                          onPress={() => confirmarPostulacionRol(rolObj.key)}
                        >
                          <Text style={{ color: t.textMain, fontWeight: "bold" }}>{rolObj.label}</Text>
                        </TouchableOpacity>
                      ))}
                      <TouchableOpacity style={[styles.loginButton, { backgroundColor: "#EF4444", padding: 10, marginTop: 10 }]} onPress={() => setModalPostularVisible(false)}>
                        <Text style={[styles.loginButtonText, { fontSize: 13 }]}>Cancelar</Text>
                      </TouchableOpacity>
                    </View>
                  )}

                  {serviciosDelDia.length > 0 ? (
                    serviciosDelDia.map((serv) => (
                      <View key={serv.id} style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.border, marginBottom: 18, padding: anchoVentana < 600 ? 12 : 18, borderRadius: 22, borderWidth: 1, shadowColor: "#26345D", shadowOpacity: 0.08, shadowRadius: 16, shadowOffset: { width: 0, height: 6 }, elevation: 3 }]}>
                        <View style={[styles.eventCardHeaderRow, { alignItems: "flex-start", flexWrap: "wrap", gap: 10, marginBottom: 10 }]}>
                          <TouchableOpacity
                            activeOpacity={0.82}
                            onPress={() => setServiciosExpandidos(actual => ({ ...actual, [String(serv.id)]: !actual[String(serv.id)] }))}
                            style={{ flex: 1, minWidth: anchoVentana < 600 ? "100%" : 180, backgroundColor: t.primary + "12", borderRadius: 14, padding: 12, borderLeftWidth: 4, borderLeftColor: t.primary }}
                          >
                            <View style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", gap: 8 }}>
                              <Text style={{ color: t.primary, fontSize: 9, fontWeight: "800", letterSpacing: 1.1, marginBottom: 4 }}>SERVICIO PROGRAMADO</Text>
                              <Text style={{ color: t.primary, fontSize: 19, fontWeight: "900" }}>{serviciosExpandidos[String(serv.id)] ? "⌃" : "⌄"}</Text>
                            </View>
                            <Text style={[styles.eventMainTitle, { color: t.textMain, fontSize: anchoVentana < 600 ? 17 : 19, lineHeight: 24 }]}>{serv.titulo}</Text>
                            <Text style={{ color: t.textSub, fontSize: 10, marginTop: 4 }}>📅 {fechaActualClave}</Text>
                            {!serviciosExpandidos[String(serv.id)] && <Text style={{ color: t.textSub, fontSize: 10, marginTop: 7 }}>Toca para ver ocupación, disponibilidad y repertorio</Text>}
                          </TouchableOpacity>
                          {(puedeEditarServicioMusical(serv)) && (
                            <View style={{ flexDirection: "row", gap: 4 }}>
                              <TouchableOpacity
                                style={[styles.editServiceBtn, { paddingVertical: 2, paddingHorizontal: 5 }]}
                                onPress={() => {
                                  setIdServicioEditando(serv.id);
                                  setNombreEvento(serv.titulo);
                                  setObservaciones(serv.observaciones);
                                  setSetlistActivo(serv.setlist || []);
                                  setCuposCorosEditando(String(serv.cuposCoros ?? 3));
                                  setOrdenBloquesEditando(serv.ordenBloquesSetlist || "lenta-rapida");
                                  setModalProgramarVisible(true);
                                }}
                              >
                                <Text style={{ fontSize: 10, color: "#FFFFFF", fontWeight: "bold" }}>✏️ Modificar</Text>
                              </TouchableOpacity>
                              {esAdminOLider && (
                                <>
                                  <TouchableOpacity
                                    style={[styles.deleteServiceBtn, { paddingVertical: 2, paddingHorizontal: 5, backgroundColor: "#B91C1C" }]}
                                    onPress={() => eliminarServicio(serv)}
                                  >
                                    <Text style={{ fontSize: 10, color: "#FFFFFF", fontWeight: "bold" }}>🗑 Eliminar</Text>
                                  </TouchableOpacity>
                                </>
                              )}
                            </View>
                          )}
                        </View>
                        {serviciosExpandidos[String(serv.id)] ? (
                        <>
                        {serv.observaciones && serv.observaciones !== "Sin observaciones" && (
                          <View style={{ backgroundColor: t.bg, borderRadius: 10, padding: 10, marginBottom: 8 }}><Text style={{ color: t.textSub, fontSize: 11, lineHeight: 17 }}>📝 {serv.observaciones}</Text></View>
                        )}
                        <View style={{ marginTop: 12, marginBottom: 14, padding: anchoVentana < 600 ? 11 : 14, borderRadius: 16, backgroundColor: t.bg, borderWidth: 1, borderColor: t.border }}>
                          <View style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginBottom: 12 }}>
                            <Text style={{ color: t.textMain, fontSize: 11, fontWeight: "800", letterSpacing: 0.6 }}>👥 OCUPACIÓN DE PUESTOS</Text>
                            <Text style={{ color: t.textSub, fontSize: 9, fontWeight: "700" }}>DISPONIBILIDAD</Text>
                          </View>
                          <View style={{ flexDirection: "row", alignItems: "stretch", gap: anchoVentana < 600 ? 7 : 12 }}>
                            <View style={{ flex: 1, minWidth: 0 }}>
                              <View style={{ backgroundColor: t.cardBg, borderRadius: 13, padding: 11, borderWidth: 1, borderColor: t.border }}>
                              <Text style={{ color: t.primary, fontSize: 11, fontWeight: "800", marginBottom: 10, letterSpacing: 0.5 }}>🎤 VOCES</Text>
                              {[
                                { key: "vozPrincipal", label: "Voz principal", personas: serv.voces?.principal && serv.voces.principal !== "Sin asignar" ? [serv.voces.principal] : [] },
                                { key: "coros", label: "Coros", personas: (serv.voces?.coros || "Sin asignar").split(",").map((x) => x.trim()).filter((x) => x && x !== "Sin asignar") },
                              ].map((puesto) => (
                                <View key={puesto.key} style={{ marginBottom: 9 }}>
                                  <Text style={{ color: t.textSub, fontSize: 11, fontWeight: "bold", marginBottom: 3 }}>{puesto.label} ({puesto.personas.length}/{puesto.key === "coros" ? Number(serv.cuposCoros ?? 3) : 1})</Text>
                                  {puesto.personas.length > 0 ? puesto.personas.map((persona, index) => (
                                    <View key={`${puesto.key}-${index}`} style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", gap: 3, marginBottom: 3 }}>
                                      <View style={{ flex: 1 }}>
                                        <Text style={{ color: t.textMain, fontSize: 11 }}>• {persona}</Text>
                                        {(() => { const a = (asignacionesPorServicio[String(serv.id)] || []).find(x => x.nombre === persona && x.rol === puesto.key); return a ? <Text style={{ color: a.respuesta === "aceptado" ? "#22C55E" : a.respuesta === "no_puede_asistir" ? "#F87171" : t.textSub, fontSize: 9, fontWeight: "800" }}>{a.respuesta === "aceptado" ? "✓ Aceptado" : a.respuesta === "no_puede_asistir" ? "✕ No puede asistir" : "◷ Pendiente"}</Text> : null; })()}
                                      </View>
                                      {esAdminOLider && (
                                        <TouchableOpacity onPress={() => retirarPostulacion(serv.id, puesto.key, persona)} style={{ backgroundColor: "#DC2626", paddingHorizontal: 6, paddingVertical: 3, borderRadius: 4 }}>
                                          <Text style={{ color: "#FFFFFF", fontSize: 9, fontWeight: "bold" }}>Retirar</Text>
                                        </TouchableOpacity>
                                      )}
                                    </View>
                                  )) : (
                                    <View style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", gap: 5 }}>
                                      <Text style={{ color: "#16A34A", fontSize: 11 }}>✓ Disponible</Text>
                                      {esAdminOLider && puesto.key !== "coros" && <TouchableOpacity onPress={() => abrirAsignacionServicio(serv.id, puesto.key)} style={{ backgroundColor: t.primary, paddingHorizontal: 7, paddingVertical: 4, borderRadius: 6 }}><Text style={{ color: "#FFFFFF", fontSize: 9, fontWeight: "800" }}>+ Asignar</Text></TouchableOpacity>}
                                    </View>
                                  )}
                                </View>
                              ))}
                              </View>
                              {esAdminOLider && (serv.voces?.coros || "").split(",").filter(x => x.trim() && x.trim() !== "Sin asignar").length < Number(serv.cuposCoros ?? 3) && (
                                <TouchableOpacity onPress={() => abrirAsignacionServicio(serv.id, "coros")} style={{ alignSelf: "flex-start", backgroundColor: t.primary, paddingHorizontal: 8, paddingVertical: 5, borderRadius: 7, marginTop: 2 }}>
                                  <Text style={{ color: "#FFFFFF", fontSize: 9, fontWeight: "800" }}>+ Asignar a coros</Text>
                                </TouchableOpacity>
                              )}
                            </View>
                            <View style={{ flex: 1, minWidth: 0, borderLeftWidth: 1, borderLeftColor: t.border, paddingLeft: anchoVentana < 600 ? 6 : 9 }}>
                              <View style={{ backgroundColor: t.cardBg, borderRadius: 13, padding: 11, borderWidth: 1, borderColor: t.border }}>
                              <Text style={{ color: t.primary, fontSize: 11, fontWeight: "800", marginBottom: 10, letterSpacing: 0.5 }}>🎸 INSTRUMENTOS</Text>
                              {[
                                { key: "piano", label: "Piano" },
                                { key: "guitarra", label: "Guitarra" },
                                { key: "bajo", label: "Bajo" },
                                { key: "bateria", label: "Batería" },
                              ].map((puesto) => {
                                const persona = serv.instrumentos?.[puesto.key];
                                const ocupado = persona && persona !== "Sin asignar";
                                return (
                                  <View key={puesto.key} style={{ marginBottom: 9 }}>
                                    <Text style={{ color: t.textSub, fontSize: 11, fontWeight: "bold", marginBottom: 3 }}>{puesto.label}</Text>
                                    {ocupado ? (
                                      <View style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", gap: 3 }}>
                                        <View style={{ flex: 1 }}>
                                          <Text style={{ color: t.textMain, fontSize: 11 }}>• {persona}</Text>
                                          {(() => { const a = (asignacionesPorServicio[String(serv.id)] || []).find(x => x.nombre === persona && x.rol === puesto.key); return a ? <Text style={{ color: a.respuesta === "aceptado" ? "#22C55E" : a.respuesta === "no_puede_asistir" ? "#F87171" : t.textSub, fontSize: 9, fontWeight: "800" }}>{a.respuesta === "aceptado" ? "✓ Aceptado" : a.respuesta === "no_puede_asistir" ? "✕ No puede asistir" : "◷ Pendiente"}</Text> : null; })()}
                                        </View>
                                        {esAdminOLider && (
                                          <TouchableOpacity onPress={() => retirarPostulacion(serv.id, puesto.key, persona)} style={{ backgroundColor: "#DC2626", paddingHorizontal: 6, paddingVertical: 3, borderRadius: 4 }}>
                                            <Text style={{ color: "#FFFFFF", fontSize: 9, fontWeight: "bold" }}>Retirar</Text>
                                          </TouchableOpacity>
                                        )}
                                      </View>
                                    ) : (
                                      <View style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", gap: 5 }}>
                                        <Text style={{ color: "#16A34A", fontSize: 11 }}>✓ Disponible</Text>
                                        {esAdminOLider && <TouchableOpacity onPress={() => abrirAsignacionServicio(serv.id, puesto.key)} style={{ backgroundColor: t.primary, paddingHorizontal: 7, paddingVertical: 4, borderRadius: 6 }}><Text style={{ color: "#FFFFFF", fontSize: 9, fontWeight: "800" }}>+ Asignar</Text></TouchableOpacity>}
                                      </View>
                                    )}
                                  </View>
                                );
                              })}
                            </View>
                            </View>
                          </View>
                        </View>


                        <View style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginTop: 5, marginBottom: 9 }}>
                          <Text style={{ color: t.textMain, fontSize: 12, fontWeight: "800", letterSpacing: 0.5 }}>🎵 REPERTORIO DEL SERVICIO</Text>
                          <View style={{ backgroundColor: t.primary + "18", paddingHorizontal: 9, paddingVertical: 4, borderRadius: 20 }}><Text style={{ color: t.primary, fontSize: 10, fontWeight: "800" }}>{serv.setlist?.length || 0} canciones</Text></View>
                        </View>
                        {serv.setlist && serv.setlist.length > 0 ? (
                          (serv.ordenBloquesSetlist === "rapida-lenta" ? ["rapida", "lenta"] : ["lenta", "rapida"]).map((tipo) => {
                            const cancionesTipo = serv.setlist.filter((s) => {
                              const tipoGuardado = (s.tipoSet || repertorio.find((c) => c.titulo?.toLowerCase() === (s.titulo || "").toLowerCase())?.tipoSet || "lenta").toLowerCase();
                              return tipoGuardado === tipo;
                            });
                            if (cancionesTipo.length === 0) return null;
                            return (
                              <View key={tipo} style={{ marginBottom: 8 }}>
                                <Text style={{ color: t.primary, fontSize: 11, fontWeight: "bold", marginBottom: 4 }}>
                                  {tipo === "lenta" ? "🕯️ LENTAS" : "⚡ RÁPIDAS"}
                                </Text>
                                {cancionesTipo.map((s, i) => (
                                  <View key={`${tipo}-${i}`} style={{ backgroundColor: t.bg, padding: 11, borderRadius: 12, borderWidth: 1, borderColor: t.border, marginBottom: 7, borderLeftWidth: 3, borderLeftColor: tipo === "lenta" ? "#8B5CF6" : "#F59E0B" }}>
                                    <Text style={{ color: t.textMain, fontSize: 11, fontWeight: "bold" }}>
                                      {i + 1}. {s.titulo} <Text style={{ color: t.textSub, fontWeight: "normal", fontSize: 10 }}>(Tono: {s.tono} | {s.bpm || "120"} BPM)</Text>
                                    </Text>
                                  </View>
                                ))}
                              </View>
                            );
                          })
                        ) : (
                          <Text style={{ color: t.textSub, fontSize: 11, marginLeft: 6, fontStyle: "italic" }}>Sin canciones agregadas al setlist.</Text>
                        )}

                        {serv.setlist && serv.setlist.length > 0 && (
                          <TouchableOpacity
                            style={{ backgroundColor: "#2563EB", padding: 11, borderRadius: 10, alignItems: "center", marginTop: 8, marginBottom: 8 }}
                            onPress={() => {
                              const setlistPreparado = serv.setlist.map(c => {
                                const deBiblioteca = repertorio.find(r =>
                                  r.titulo && c.titulo &&
                                  r.titulo.toLowerCase() === c.titulo.toLowerCase()
                                ) || {};
                                return {
                                  ...c,
                                  bpm: c.bpm || deBiblioteca.bpm || "120",
                                  compas: c.compas || deBiblioteca.compas || "4/4",
                                  tono: c.tono || deBiblioteca.tono || "C"
                                };
                              });
                              setSetlistEnVivoActual(setlistPreparado);
                              setIndiceCancionEnVivo(0);
                               setSemitonosEnVivo(0);
                               setModoNashvilleEnVivo(false);
                              setModoEnVivoActivo(true);
                              setMetronomoActivo(false);
                              setAvanceAutomaticoActivo(false);
                            }}
                          >
                            <Text style={{ color: "#FFFFFF", fontWeight: "bold", fontSize: 12 }}>▶️ Modo en vivo</Text>
                          </TouchableOpacity>
                        )}

                        <View style={{ marginTop: 8, gap: 6 }}>
                          <TouchableOpacity style={[styles.whatsappBtn, { padding: 11, borderRadius: 10 }]} onPress={() => enviarPorWhatsApp(serv)}>
                            <Text style={[styles.actionBtnText, { fontSize: 12 }]}>🚀 Enviar setlist por WhatsApp</Text>
                          </TouchableOpacity>
                          <TouchableOpacity
                            style={[styles.postulateBtn, { padding: 11, borderRadius: 10 }]}
                            onPress={() => { setIdServicioPostulando(serv.id); setModalPostularVisible(true); }}
                          >
                            <Text style={[styles.actionBtnText, { fontSize: 12 }]}>Postularme (Confirmar asistencia)</Text>
                          </TouchableOpacity>
                        </View>
                        </>
                        ) : null}
                      </View>
                    ))
                  ) : (
                    <View style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.border }]}>
                      <Text style={{ color: t.textSub, textAlign: "center", padding: 10 }}>No hay servicios programados para este día en {sedeActual.nombre}.</Text>
                    </View>
                  )}
                </>
              )}

              {pestana === "ajustes" && (
                <View style={{ width: "100%" }}>
                  <View style={{ backgroundColor: t.banner, borderRadius: esMovil ? 19 : 25, padding: esMovil ? 18 : 26, marginBottom: 18 }}>
                    <Text style={{ color: "#DCDFFF", fontSize: 10, fontWeight: "900", letterSpacing: 1.5 }}>SOUNDTEAM · PREFERENCIAS</Text>
                    <Text style={{ color: "#FFFFFF", fontSize: esMovil ? 25 : 32, fontWeight: "900", marginTop: 8 }}>Ajustes</Text>
                    <Text style={{ color: "#E8EAFE", fontSize: 12, marginTop: 6 }}>Administra tu perfil y la apariencia de tu aplicación.</Text>
                  </View>
                  {rolUsuario === "propietario" && (
                    <View style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.primary, borderWidth: 1, padding: esMovil ? 16 : 22 }]}>

                      <Text style={{ color: t.primary, fontSize: 10, fontWeight: "900", letterSpacing: 1.3, marginBottom: 7 }}>ADMINISTRACIÓN DE SOUNDTEAM</Text>
                      <Text style={{ color: t.textMain, fontSize: 18, fontWeight: "900", marginBottom: 6 }}>Crear otra organización</Text>
                      <Text style={{ color: t.textSub, fontSize: 11, lineHeight: 18, marginBottom: 14 }}>Registra otra iglesia o ministerio con sus propios integrantes, sedes, servicios y repertorio. Sus datos quedarán separados de {perfilActivo?.organizacion_nombre || "esta organización"}.</Text>
                      <TextInput value={nombreNuevaOrganizacion} onChangeText={setNombreNuevaOrganizacion} placeholder="Nombre de la iglesia u organización" placeholderTextColor={t.textSub} maxLength={120} editable={!creandoOrganizacion} style={[styles.loginInput, { backgroundColor: t.bg, borderColor: t.border, color: t.textMain, borderRadius: 11, marginBottom: 10 }]} />
                      <TouchableOpacity onPress={crearOrganizacion} disabled={creandoOrganizacion || !nombreNuevaOrganizacion.trim()} style={{ backgroundColor: t.primary, borderRadius: 11, padding: 14, alignItems: "center", opacity: creandoOrganizacion || !nombreNuevaOrganizacion.trim() ? 0.55 : 1 }}>
                        <Text style={{ color: "#FFFFFF", fontWeight: "900", fontSize: 12 }}>{creandoOrganizacion ? "Creando organización..." : "＋ Crear organización"}</Text>
                      </TouchableOpacity>
                      <Text style={{ color: t.textSub, fontSize: 10, lineHeight: 16, marginTop: 10 }}>Tu cuenta quedará como propietario de la nueva organización. Se creará inicialmente con una sede General; podrás administrar sus integrantes desde ese espacio.</Text>
                    </View>
                  )}
                  <View style={{ backgroundColor: "#073B78", borderColor: "#27A7FF", borderWidth: 1.5, borderRadius: esMovil ? 19 : 24, padding: esMovil ? 17 : 23, marginBottom: 18, overflow: "hidden", shadowColor: "#168BFF", shadowOpacity: 0.38, shadowRadius: 18, shadowOffset: { width: 0, height: 7 }, elevation: 8 }}>
                    <View style={{ position: "absolute", top: -38, right: -22, width: 150, height: 150, borderRadius: 75, backgroundColor: "#168BFF", opacity: 0.22 }} />
                    <View style={{ position: "absolute", bottom: -55, right: 65, width: 125, height: 125, borderRadius: 63, backgroundColor: "#8B5CF6", opacity: 0.22 }} />
                    <View style={{ flexDirection: "row", alignItems: "center", gap: 12, marginBottom: 15 }}>
                      <View style={{ width: 46, height: 46, borderRadius: 15, backgroundColor: "#FFFFFF20", borderWidth: 1, borderColor: "#8BD4FF", alignItems: "center", justifyContent: "center" }}>
                        <Text style={{ fontSize: 25 }}>✨</Text>
                      </View>
                      <View style={{ flex: 1 }}>
                        <Text style={{ color: "#FFFFFF", fontSize: esMovil ? 18 : 21, fontWeight: "900" }}>Invita a tu equipo</Text>
                        <Text style={{ color: "#A9D9FF", fontSize: 10, fontWeight: "900", letterSpacing: 1, marginTop: 3 }}>SOUNDTEAM · CRECEMOS JUNTOS</Text>
                      </View>
                      <Text style={{ color: "#8BD4FF", fontSize: 22 }}>✦</Text>
                    </View>
                    <Text style={{ color: "#E4F3FF", fontSize: 12, lineHeight: 19, marginBottom: 16 }}>Comparte el enlace y permite que tu equipo llegue directamente a la aplicación.</Text>
                    <TouchableOpacity onPress={copiarEnlaceApp} activeOpacity={0.82} style={{ backgroundColor: "#21A5FF", borderColor: "#8BD4FF", borderWidth: 1, borderRadius: 15, paddingHorizontal: 19, paddingVertical: 13, minHeight: 48, flexDirection: "row", alignItems: "center", justifyContent: "center", gap: 10, alignSelf: "flex-start", shadowColor: "#39B8FF", shadowOpacity: 0.5, shadowRadius: 10, shadowOffset: { width: 0, height: 4 }, elevation: 5 }}>
                      <Text style={{ color: "#FFFFFF", fontSize: 18, fontWeight: "900" }}>↗</Text>
                      <Text style={{ color: "#FFFFFF", fontSize: 14, fontWeight: "900" }}>Compartir enlace</Text>
                    </TouchableOpacity>
                    {!!mensajeInvitacion && <Text style={{ color: "#BDE7FF", fontSize: 11, fontWeight: "800", marginTop: 12 }}>{mensajeInvitacion}</Text>}
                  </View>
                  <View style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.primary, borderWidth: 1, padding: esMovil ? 16 : 22, marginBottom: 18 }]}>
                    <Text style={{ color: t.primary, fontSize: 10, fontWeight: "900", letterSpacing: 1.2, marginBottom: 6 }}>SOUNDTEAM · DESCARGAS</Text>
                    <Text style={{ color: t.textMain, fontSize: 18, fontWeight: "900", marginBottom: 6 }}>Instala SoundTeam en tus dispositivos</Text>
                    <Text style={{ color: t.textSub, fontSize: 11, lineHeight: 18, marginBottom: 14 }}>Consulta las versiones disponibles y descarga el instalador correspondiente a tu dispositivo. La descarga se realiza desde los lanzamientos oficiales de SoundTeam.</Text>
                    <View style={{ flexDirection: esMovil ? "column" : "row", flexWrap: "wrap", gap: 9 }}>
                      {[
                        { label: "Android · APK", icon: "🤖" },
                        { label: "Windows · EXE", icon: "🖥️" },
                        { label: "Mac · DMG", icon: "🍎" },
                      ].map((plataforma) => (
                        <TouchableOpacity key={plataforma.label} onPress={() => Linking.openURL("https://github.com/John-workship/SoundTeam/releases")} activeOpacity={0.82} style={{ flex: 1, minWidth: esMovil ? "100%" : 150, backgroundColor: t.bg, borderColor: t.border, borderWidth: 1, borderRadius: 11, paddingVertical: 13, paddingHorizontal: 12, alignItems: "center", justifyContent: "center" }}>
                          <Text style={{ color: t.textMain, fontSize: 12, fontWeight: "900" }}>{plataforma.icon} {plataforma.label}</Text>
                          <Text style={{ color: t.primary, fontSize: 10, fontWeight: "800", marginTop: 5 }}>Ver versiones disponibles ↗</Text>
                        </TouchableOpacity>
                      ))}
                    </View>
                  </View>
                  <View style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.border, padding: esMovil ? 16 : 22 }]}>
                    <Text style={{ color: t.primary, fontSize: 10, fontWeight: "900", letterSpacing: 1.2, marginBottom: 14 }}>PERFIL DEL USUARIO</Text>
                    <View style={{ alignItems: "center", marginBottom: 18 }}>
                      {fotoPerfil ? <Image source={{ uri: fotoPerfil }} style={{ width: 104, height: 104, borderRadius: 52, borderWidth: 2, borderColor: t.primary }} /> : <View style={{ width: 104, height: 104, borderRadius: 52, backgroundColor: t.primary, alignItems: "center", justifyContent: "center" }}><Text style={{ color: "#FFFFFF", fontSize: 34, fontWeight: "900" }}>{(usuario || "U").split(" ").map(p => p[0]).join("").slice(0,2).toUpperCase()}</Text></View>}
                      <View style={{ flexDirection: "row", gap: 10, marginTop: 12, flexWrap: "wrap", justifyContent: "center" }}>
                        <TouchableOpacity onPress={seleccionarFotoPerfil} disabled={guardandoPerfil} style={{ backgroundColor: t.primary, paddingVertical: 9, paddingHorizontal: 14, borderRadius: 10 }}><Text style={{ color: "#FFFFFF", fontSize: 11, fontWeight: "800" }}>＋ Cambiar foto</Text></TouchableOpacity>
                        {!!fotoPerfil && <TouchableOpacity onPress={quitarFotoPerfil} disabled={guardandoPerfil} style={{ backgroundColor: t.bg, borderWidth: 1, borderColor: t.border, paddingVertical: 9, paddingHorizontal: 14, borderRadius: 10 }}><Text style={{ color: t.textMain, fontSize: 11, fontWeight: "800" }}>Quitar foto</Text></TouchableOpacity>}
                      </View>
                    </View>
                    <Text style={[styles.inputLabel, { color: t.textMain }]}>Nombre de perfil</Text>
                    <TextInput value={nombrePerfilInput} onChangeText={setNombrePerfilInput} placeholder="Tu nombre" placeholderTextColor={t.textSub} style={[styles.loginInput, { backgroundColor: t.bg, borderColor: t.border, color: t.textMain, borderRadius: 11, marginBottom: 12 }]} />
                    <TouchableOpacity onPress={() => guardarPerfilPersonal()} disabled={guardandoPerfil} style={{ backgroundColor: t.primary, borderRadius: 11, padding: 13, alignItems: "center", opacity: guardandoPerfil ? 0.6 : 1 }}><Text style={{ color: "#FFFFFF", fontWeight: "900", fontSize: 12 }}>{guardandoPerfil ? "Guardando..." : "Guardar cambios"}</Text></TouchableOpacity>
                    <Text style={{ color: t.textSub, fontSize: 10, lineHeight: 16, marginTop: 10 }}>Este nombre solo cambia cómo aparece tu perfil. No modifica los nombres usados en la programación de servicios ni los datos de otros integrantes.</Text>
                  </View>
                  <View style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.border, padding: esMovil ? 16 : 22 }]}>
                    <Text style={{ color: t.primary, fontSize: 10, fontWeight: "900", letterSpacing: 1.2, marginBottom: 5 }}>APARIENCIA</Text>
                    <Text style={{ color: t.textMain, fontSize: 17, fontWeight: "900", marginBottom: 5 }}>Tema de la aplicación</Text>
                    <Text style={{ color: t.textSub, fontSize: 11, marginBottom: 14 }}>Selecciona los colores que prefieras.</Text>
                    <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 8 }}>
                      {Object.keys(TEMAS).map(keyTema => {
                        const activo = nombreTema === keyTema;
                        return <TouchableOpacity key={keyTema} onPress={() => setNombreTema(keyTema)} style={{ paddingVertical: 10, paddingHorizontal: 13, borderRadius: 11, backgroundColor: activo ? t.primary : t.bg, borderWidth: 1, borderColor: activo ? t.primary : t.border }}><Text style={{ color: activo ? "#FFFFFF" : t.textMain, fontSize: 11, fontWeight: activo ? "900" : "600" }}>{TEMAS[keyTema].nombre}</Text></TouchableOpacity>;
                      })}
                    </View>
                  </View>
                </View>
              )}

              {pestana === "equipo" && esAdminOLider && (
                <View style={{ width: "100%" }}>
                  <View style={{ backgroundColor: t.banner, borderRadius: esMovil ? 19 : 25, padding: esMovil ? 18 : 26, marginBottom: 16, overflow: "hidden", shadowColor: t.banner, shadowOpacity: 0.18, shadowRadius: 17, shadowOffset: { width: 0, height: 7 }, elevation: 3 }}>
                    <Text style={{ color: "#DCDFFF", fontSize: 10, fontWeight: "900", letterSpacing: 1.6 }}>SOUNDTEAM · ADMINISTRACIÓN</Text>
                    <Text style={{ color: "#FFFFFF", fontSize: esMovil ? 25 : 32, fontWeight: "900", marginTop: 8 }}>Tu equipo, en sintonía.</Text>
                    <Text style={{ color: "#E8EAFE", fontSize: 12, lineHeight: 19, marginTop: 7, maxWidth: 540 }}>Administra los integrantes, sus permisos musicales y el acceso a la sede {sedeActual.nombre}.</Text>
                    <View style={{ flexDirection: "row", gap: 9, marginTop: 18 }}>
                      <View style={{ flex: 1, backgroundColor: "#FFFFFF20", borderWidth: 1, borderColor: "#FFFFFF25", borderRadius: 13, padding: 12 }}><Text style={{ color: "#FFFFFF", fontSize: 23, fontWeight: "900" }}>{integrantesActivosSeccion.length}</Text><Text style={{ color: "#E8EAFE", fontSize: 9, fontWeight: "800", letterSpacing: 0.6, marginTop: 3 }}>INTEGRANTES ACTIVOS</Text></View>
                      <View style={{ flex: 1, backgroundColor: "#FFFFFF20", borderWidth: 1, borderColor: "#FFFFFF25", borderRadius: 13, padding: 12 }}><Text style={{ color: "#FFFFFF", fontSize: 23, fontWeight: "900" }}>{integrantesActivosSeccion.filter(m => m.rolAcceso === "lider").length}</Text><Text style={{ color: "#E8EAFE", fontSize: 9, fontWeight: "800", letterSpacing: 0.6, marginTop: 3 }}>LÍDERES</Text></View>
                      <View style={{ flex: 1, backgroundColor: "#FFFFFF20", borderWidth: 1, borderColor: "#FFFFFF25", borderRadius: 13, padding: 12 }}><Text style={{ color: "#FFFFFF", fontSize: 23, fontWeight: "900" }}>{integrantesActivosSeccion.filter(m => Array.isArray(m.rolesMusicales) && m.rolesMusicales.length > 0).length}</Text><Text style={{ color: "#E8EAFE", fontSize: 9, fontWeight: "800", letterSpacing: 0.6, marginTop: 3 }}>CON ROL MUSICAL</Text></View>
                    </View>
                  </View>
                  <View style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.border, padding: esMovil ? 14 : 22 }]}>
                  <View style={{ flexDirection: esMovil ? "column" : "row", justifyContent: "space-between", alignItems: esMovil ? "stretch" : "center", gap: 12, marginBottom: 16 }}>
                    <View style={{ flex: 1 }}>
                      <Text style={{ color: t.primary, fontSize: 9, fontWeight: "900", letterSpacing: 1.4, marginBottom: 5 }}>PERSONAS Y PERMISOS</Text>
                      <Text style={[styles.cardTitle, { color: t.textMain, marginBottom: 0 }]}>Miembros de {sedeActual.nombre}</Text>
                      <Text style={{ color: t.textSub, fontSize: 11, marginTop: 4 }}>{integrantesActivosSeccion.length} integrantes activos en esta sede</Text>
                    </View>
                    <TouchableOpacity
                      style={[styles.programBtn, { backgroundColor: t.primary }]}
                      onPress={() => {
                        setIdMiembroEditando(null);
                        setSedeDestinoNuevo(sedeIdSeleccionada);
                        setNombreNuevoMiembro("");
                        setEmailNuevoMiembro("");
                        setRolAccesoNuevo("miembro");
                        setRolesMusicalesNuevo([]);
                        setModalMiembroVisible(true);
                      }}
                    >
                      <Text style={styles.programBtnText}>＋ Agregar integrante</Text>
                    </TouchableOpacity>
                    {["propietario","admin","admin_sede"].includes(rolUsuario) && (
                      <TouchableOpacity
                        style={[styles.programBtn, { backgroundColor: vistaEquipo === "auditoria" ? t.primary : t.bg, borderWidth: 1, borderColor: t.primary }]}
                        onPress={() => {
                          if (vistaEquipo === "auditoria") {
                            setVistaEquipo("miembros");
                          } else {
                            setVistaEquipo("auditoria");
                            setFiltroAuditoriaSede("");
                            cargarAuditoria("");
                          }
                        }}
                      >
                        <Text style={[styles.programBtnText, { color: vistaEquipo === "auditoria" ? "#FFFFFF" : t.primary }]}>▤ Auditoría</Text>
                      </TouchableOpacity>
                    )}
                  </View>


                  {modalMiembroVisible && (
                    <View style={[styles.card, { backgroundColor: t.bg, borderColor: t.primary, borderWidth: 1, borderRadius: 16, padding: 17, marginBottom: 16 }]}>
                      <Text style={[styles.cardTitle, { color: t.textMain, fontSize: 16 }]}>
                        {idMiembroEditando !== null ? "✏️ Modificar Miembro" : `➕ Nuevo Miembro`}
                      </Text>
                      <TextInput
                        style={[styles.loginInput, { backgroundColor: t.cardBg, borderColor: t.border, color: t.textMain, borderRadius: 11, marginBottom: 10, minHeight: 46 }]}
                        placeholder="Nombre"
                        placeholderTextColor={t.textSub}
                        value={nombreNuevoMiembro}
                        onChangeText={setNombreNuevoMiembro}
                      />
                      <TextInput
                        style={[styles.loginInput, { backgroundColor: t.cardBg, borderColor: t.border, color: t.textMain, borderRadius: 11, marginBottom: 10, minHeight: 46 }]}
                        placeholder="Correo electrónico"
                        placeholderTextColor={t.textSub}
                        keyboardType="email-address"
                        autoCapitalize="none"
                        value={emailNuevoMiembro}
                        onChangeText={setEmailNuevoMiembro}
                      />
                      {rolUsuario === "propietario" && idMiembroEditando !== null && (
                        <View style={{ marginBottom: 12 }}>
                          <Text style={[styles.inputLabel, { color: t.textMain, marginTop: 4 }]}>Sede asignada</Text>
                          <Text style={{ color: t.textSub, fontSize: 10, marginBottom: 7 }}>Solo el propietario puede trasladar integrantes entre sedes.</Text>
                          <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 7 }}>
                            {SEDES_DISPONIBLES.map((sede) => {
                              const activa = sedeDestinoNuevo === sede.id;
                              return (
                                <TouchableOpacity key={sede.id} onPress={() => setSedeDestinoNuevo(sede.id)} style={{ borderRadius: 10, borderWidth: 1, borderColor: activa ? t.primary : t.border, backgroundColor: activa ? t.primary : t.cardBg, paddingHorizontal: 11, paddingVertical: 9 }}>
                                  <Text style={{ color: activa ? "#FFFFFF" : t.textMain, fontSize: 10, fontWeight: "800" }}>{sede.nombre}{activa ? " ✓" : ""}</Text>
                                </TouchableOpacity>
                              );
                            })}
                          </View>
                        </View>
                      )}
                      <Text style={[styles.inputLabel, { color: t.textMain, marginTop: 4 }]}>Permisos musicales</Text>
                      <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 7, marginBottom: 12 }}>
                        {[
                          { key: "vozPrincipal", label: "🎤 Voz principal" },
                          { key: "coros", label: "👥 Coros" },
                          { key: "piano", label: "🎹 Piano" },
                          { key: "guitarra", label: "🎸 Guitarra" },
                          { key: "bajo", label: "🎸 Bajo" },
                          { key: "bateria", label: "🥁 Batería" },
                        ].map((op) => {
                          const activo = rolesMusicalesNuevo.includes(op.key);
                          return (
                            <TouchableOpacity
                              key={op.key}
                              onPress={() => setRolesMusicalesNuevo(actual => activo ? actual.filter(r => r !== op.key) : [...actual, op.key])}
                              style={{ paddingHorizontal: 12, paddingVertical: 10, minHeight: 40, justifyContent: "center", borderRadius: 10, borderWidth: 1, borderColor: activo ? t.primary : t.border, backgroundColor: activo ? t.primary : t.cardBg }}
                            >
                              <Text style={{ color: activo ? "#FFFFFF" : t.textMain, fontSize: 11, fontWeight: "bold" }}>{op.label} {activo ? "✓" : "+"}</Text>
                            </TouchableOpacity>
                          );
                        })}
                      </View>
                      {esAdmin && idMiembroEditando !== null && integrantes.find(m => m.id === idMiembroEditando)?.tieneCuenta === true && (
                        <>
                          <Text style={[styles.inputLabel, { color: t.textMain }]}>Nivel de acceso</Text>
                          <View style={{ flexDirection: "row", gap: 8, marginBottom: 12 }}>
                            {[
                              { key: "miembro", label: "Miembro" },
                              { key: "lider", label: "Líder" },
                              { key: "admin_sede", label: "Administrador de sede" },
                              ...(rolUsuario === "propietario" ? [{ key: "admin", label: "Administrador de organización" }] : []),
                            ].map(op => (
                              <TouchableOpacity
                                key={op.key}
                                onPress={() => setRolAccesoNuevo(op.key)}
                                style={{ flex: 1, padding: 11, minHeight: 44, justifyContent: "center", borderRadius: 10, borderWidth: 1, borderColor: rolAccesoNuevo === op.key ? t.primary : t.border, backgroundColor: rolAccesoNuevo === op.key ? t.primary : t.cardBg }}
                              >
                                <Text style={{ color: rolAccesoNuevo === op.key ? "#FFFFFF" : t.textMain, textAlign: "center", fontWeight: "bold" }}>{op.label}</Text>
                              </TouchableOpacity>
                            ))}
                          </View>
                        </>
                      )}
                      <Text style={{ color: t.textSub, fontSize: 11, lineHeight: 17, marginBottom: 10 }}>
                        Para iniciar sesión, la cuenta debe existir también en Supabase → Authentication → Users con este mismo correo.
                      </Text>
                      <TouchableOpacity
                        style={[styles.loginButton, { backgroundColor: t.primary, padding: 10, marginTop: 6 }]}
                        onPress={async () => {
                          if (nombreNuevoMiembro.trim() !== "") {
                            const miembroActual = idMiembroEditando !== null ? integrantes.find(m => m.id === idMiembroEditando) : null;
                            const sedeOrigen = miembroActual?.sedeId || sedeIdSeleccionada;
                            const requiereTraslado = rolUsuario === "propietario" && idMiembroEditando !== null && sedeDestinoNuevo !== sedeOrigen;
                            if (requiereTraslado && !confirm(`¿Trasladar a ${nombreNuevoMiembro.trim()} de ${sedeOrigen} a ${sedeDestinoNuevo}? Su membresía y su historial se conservarán.`)) return;
                            const correoMiembro = emailNuevoMiembro.trim().toLowerCase();
                            if (!correoMiembro) { alert("Ingresa el correo que usará para iniciar sesión."); return; }
                            if (!organizacionId || !actorIntegranteId) { alert("No hay una organización y perfil activos."); return; }
                            const { data: integranteGuardado, error: errorIntegrante } = await supabase.rpc("soundteam_guardar_integrante_v2", {
                              p_organizacion_id: organizacionId,
                              p_actor_integrante_id: actorIntegranteId,
                              p_integrante_id: idMiembroEditando,
                              p_nombre: nombreNuevoMiembro.trim(),
                              p_email: correoMiembro,
                              p_roles_musicales: rolesMusicalesNuevo,
                            });
                            if (errorIntegrante) { alert(`No se pudo guardar el integrante: ${errorIntegrante.message}`); return; }
                            const idObjetivo = Number(integranteGuardado);
                            if (idMiembroEditando !== null && esAdmin) {
                              const rolActual = integrantes.find(m => m.id === idMiembroEditando)?.rolAcceso || "miembro";
                              if (rolActual !== rolAccesoNuevo) {
                                const { error: errorRol } = await supabase.rpc("soundteam_asignar_rol_membresia_v2", {
                                  p_organizacion_id: organizacionId,
                                  p_actor_integrante_id: actorIntegranteId,
                                  p_objetivo_integrante_id: idObjetivo,
                                  p_nuevo_rol: rolAccesoNuevo,
                                });
                                if (errorRol) { alert(`El perfil se guardó, pero no se pudo cambiar el rol: ${errorRol.message}`); await sincronizarDatosApp(); return; }
                              }
                            }
                            if (requiereTraslado) {
                              const { error: errorTraslado } = await supabase.rpc("soundteam_trasladar_integrante_sede_v2", {
                                p_organizacion_id: organizacionId,
                                p_actor_integrante_id: actorIntegranteId,
                                p_objetivo_integrante_id: idObjetivo,
                                p_nueva_sede_id: sedeDestinoNuevo,
                              });
                              if (errorTraslado) {
                                alert(`Los datos del integrante se guardaron, pero no se pudo trasladar de sede: ${errorTraslado.message}`);
                                await sincronizarDatosApp();
                                return;
                              }
                            }
                            if (idMiembroEditando === null) {
                              if (esAdmin || rolUsuario === "admin_sede") {
                                const { data: invitacion, error: errorInvitacion } = await supabase.rpc("soundteam_crear_invitacion_v2", {
                                  p_organizacion_id: organizacionId,
                                  p_actor_integrante_id: actorIntegranteId,
                                  p_integrante_id: idObjetivo,
                                  p_email: correoMiembro,
                                });
                                if (errorInvitacion) {
                                  alert(`Perfil creado. No se pudo generar la invitación: ${errorInvitacion.message}`);
                                } else {
                                  const token = Array.isArray(invitacion) ? invitacion[0]?.token : null;
                                  alert(token
                                    ? `Perfil creado. Comparte este token de invitación con ${correoMiembro}; vence en 72 horas:\n\n${token}\n\nLa persona debe iniciar sesión con ese mismo correo y aceptar la invitación.`
                                    : "Perfil creado, pero el servidor no devolvió el token de invitación.");
                                }
                              } else {
                                alert("Perfil creado. Un administrador de organización o de sede debe generar la invitación de acceso.");
                              }
                            }
                            await sincronizarDatosApp();
                            setModalMiembroVisible(false);
                            setIdMiembroEditando(null);
                          } else { alert("⚠️ Ingresa el nombre."); }
                        }}
                      >
                        <Text style={styles.loginButtonText}>Guardar</Text>
                      </TouchableOpacity>
                    </View>
                  )}

                  {vistaEquipo === "miembros" && (
                    <>
                  <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 7, marginBottom: 14 }}>
                    {[
                      { key: "activo", label: `Activos (${integrantesActivosSeccion.length})` },
                      { key: "suspendido", label: `Suspendidos (${integrantesSeccionEquipo.filter(m => m.estadoMembresia === "suspendido").length})` },
                      { key: "retirado", label: `Retirados (${integrantesSeccionEquipo.filter(m => m.estadoMembresia === "retirado").length})` },
                      { key: "invitado", label: `Invitados (${integrantesSeccionEquipo.filter(m => m.estadoMembresia === "invitado").length})` },
                      { key: "todos", label: `Todos (${integrantesSeccionEquipo.length})` },
                    ].map((filtro) => (
                      <TouchableOpacity key={filtro.key} onPress={() => setFiltroEstadoIntegrantes(filtro.key)} style={{ paddingHorizontal: 11, paddingVertical: 8, borderRadius: 20, borderWidth: 1, borderColor: filtroEstadoIntegrantes === filtro.key ? t.primary : t.border, backgroundColor: filtroEstadoIntegrantes === filtro.key ? t.primary : t.bg }}>
                        <Text style={{ color: filtroEstadoIntegrantes === filtro.key ? "#FFFFFF" : t.textMain, fontSize: 10, fontWeight: "800" }}>{filtro.label}</Text>
                      </TouchableOpacity>
                    ))}
                  </View>
                  {integrantesFiltradosSeccion.map((int) => (
                    <View key={int.id} style={[styles.memberCard, { backgroundColor: t.cardBg, borderColor: t.border, borderRadius: 16, padding: esMovil ? 13 : 17, marginBottom: 10, borderWidth: 1 }]}>
                      <View style={[styles.memberHeaderRow, esMovil && { flexDirection: "column", alignItems: "stretch", gap: 10 }]}>
                        <View style={{ flex: 1, minWidth: 0, width: esMovil ? "100%" : undefined, paddingRight: 0 }}><Text numberOfLines={2} style={[styles.memberTitle, { color: t.textMain, fontSize: 14, fontWeight: "900" }]}>{int.nombre}</Text><Text style={{ color: t.textSub, fontSize: 10, marginTop: 3 }}>{int.rolAcceso === "propietario" ? "PROPIETARIO" : int.rolAcceso === "admin" ? "ADMINISTRADOR" : int.rolAcceso === "lider" ? "LÍDER DE SEDE" : int.rolAcceso === "admin_sede" ? "ADMINISTRADOR DE SEDE" : "INTEGRANTE"} · {int.estadoMembresia === "suspendido" ? "SUSPENDIDO" : int.estadoMembresia === "retirado" ? "RETIRADO" : int.estadoMembresia === "invitado" ? "INVITADO" : "ACTIVO"}</Text></View>
                        <View style={{ flexDirection: "row", flexWrap: "wrap", justifyContent: esMovil ? "flex-start" : "flex-end", alignItems: "center", gap: 7, width: esMovil ? "100%" : undefined }}>
                          {int.tieneCuenta === true && int.estadoMembresia === "activo" && int.rolAcceso !== "propietario" && (esAdmin || (["admin_sede","lider"].includes(rolUsuario) && int.rolAcceso === "miembro")) && (
                            <TouchableOpacity
                              disabled={generandoClaveTemporalId === int.id}
                              style={{ backgroundColor: "#2563EB", opacity: generandoClaveTemporalId === int.id ? 0.6 : 1, paddingHorizontal: 10, paddingVertical: 8, borderRadius: 9, minHeight: 34, justifyContent: "center" }}
                              onPress={() => generarClaveTemporal(int)}
                            >
                              <Text style={{ color: "#FFFFFF", fontSize: 11, fontWeight: "bold" }}>{generandoClaveTemporalId === int.id ? "Generando..." : "🔑 Clave temporal"}</Text>
                            </TouchableOpacity>
                          )}
                          {(int.estadoMembresia === "activo" && int.rolAcceso !== "propietario" && (rolUsuario === "propietario" || (esAdmin && int.rolAcceso !== "admin") || int.rolAcceso === "miembro")) && (
                            <TouchableOpacity
                              style={{ backgroundColor: t.primary, paddingHorizontal: 11, paddingVertical: 8, borderRadius: 9, minHeight: 34, justifyContent: "center" }}
                              onPress={() => {
                                setIdMiembroEditando(int.id);
                                setSedeDestinoNuevo(int.sedeId || "general");
                                setNombreNuevoMiembro(int.nombre || "");
                                setEmailNuevoMiembro(int.email || "");
                                setRolAccesoNuevo(["miembro","lider","admin_sede","admin"].includes(int.rolAcceso) ? int.rolAcceso : "miembro");
                                setRolesMusicalesNuevo(Array.isArray(int.rolesMusicales) ? int.rolesMusicales : []);
                                setModalMiembroVisible(true);
                              }}
                            >
                              <Text style={{ color: "#FFFFFF", fontSize: 11, fontWeight: "bold" }}>✏️ Editar</Text>
                            </TouchableOpacity>
                          )}
                          {int.tieneCuenta === false && (esAdmin || rolUsuario === "admin_sede") && (
                            <>
                              <TouchableOpacity
                                style={{ backgroundColor: "#2563EB", paddingHorizontal: 10, paddingVertical: 8, borderRadius: 9, minHeight: 34, justifyContent: "center" }}
                                onPress={() => generarInvitacionIntegrante(int)}
                              >
                                <Text style={{ color: "#FFFFFF", fontSize: 11, fontWeight: "bold" }}>Invitar / renovar</Text>
                              </TouchableOpacity>
                              <TouchableOpacity
                                style={{ backgroundColor: "#B45309", paddingHorizontal: 10, paddingVertical: 8, borderRadius: 9, minHeight: 34, justifyContent: "center" }}
                                onPress={() => revocarInvitacionIntegrante(int)}
                              >
                                <Text style={{ color: "#FFFFFF", fontSize: 11, fontWeight: "bold" }}>Revocar invitación</Text>
                              </TouchableOpacity>
                            </>
                          )}
                          {int.estadoMembresia === "suspendido" && (
                            <TouchableOpacity
                              style={{ backgroundColor: "#15803D", paddingHorizontal: 10, paddingVertical: 8, borderRadius: 9, minHeight: 34, justifyContent: "center" }}
                              onPress={() => reactivarIntegrante(int)}
                            >
                              <Text style={{ color: "#FFFFFF", fontSize: 11, fontWeight: "bold" }}>Reactivar</Text>
                            </TouchableOpacity>
                          )}
                          {int.estadoMembresia === "activo" && int.rolAcceso !== "propietario" && (
                            <TouchableOpacity
                              style={{ backgroundColor: "#B45309", paddingHorizontal: 10, paddingVertical: 8, borderRadius: 9, minHeight: 34, justifyContent: "center" }}
                              onPress={() => suspenderIntegrante(int)}
                            >
                              <Text style={{ color: "#FFFFFF", fontSize: 11, fontWeight: "bold" }}>Suspender</Text>
                            </TouchableOpacity>
                          )}
                          {["activo","suspendido","invitado"].includes(int.estadoMembresia) && int.rolAcceso !== "propietario" && (
                            <TouchableOpacity
                              style={{ backgroundColor: "#B91C1C", paddingHorizontal: 10, paddingVertical: 8, borderRadius: 9, minHeight: 34, justifyContent: "center" }}
                              onPress={() => retirarIntegrante(int)}
                            >
                              <Text style={{ color: "#FFFFFF", fontSize: 11, fontWeight: "bold" }}>{(rolUsuario === "propietario" || rolUsuario === "admin") ? "Eliminar" : "Retirar"}</Text>
                            </TouchableOpacity>
                          )}
                          {int.estadoMembresia === "retirado" && (
                            <Text style={{ color: "#F87171", fontSize: 10, fontWeight: "900", paddingHorizontal: 8, paddingVertical: 7 }}>RETIRADO</Text>
                          )}
                        </View>
                      </View>
                      {esAdminOLider && <Text style={{ color: t.textSub, fontSize: 11, marginTop: 9, lineHeight: 17 }}>{int.email || "Correo no registrado"}</Text>}
                      <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 6, marginTop: 9 }}>
                        {(Array.isArray(int.rolesMusicales) ? int.rolesMusicales : []).length > 0 ? (Array.isArray(int.rolesMusicales) ? int.rolesMusicales : []).map(rol => {
                          const nombres = { vozPrincipal: "Voz principal", coros: "Coros", piano: "Piano", guitarra: "Guitarra", bajo: "Bajo", bateria: "Batería" };
                          return <View key={rol} style={{ backgroundColor: t.primary + "16", borderRadius: 20, paddingHorizontal: 9, paddingVertical: 5 }}><Text style={{ color: t.primary, fontSize: 9, fontWeight: "800" }}>{nombres[rol] || rol}</Text></View>;
                        }) : <Text style={{ color: t.textSub, fontSize: 10, fontStyle: "italic" }}>Sin permisos musicales asignados</Text>}
                      </View>
                    </View>
                  ))}
                    </>
                  )}
                  {vistaEquipo === "auditoria" && (
                    <View style={{ backgroundColor: t.bg, borderColor: t.border, borderWidth: 1, borderRadius: 14, padding: esMovil ? 12 : 16 }}>
                      <View style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", gap: 10, marginBottom: 12 }}>
                        <View style={{ flex: 1 }}>
                          <Text style={{ color: t.textMain, fontSize: 15, fontWeight: "900" }}>Registro de auditoría</Text>
                          <Text style={{ color: t.textSub, fontSize: 10, marginTop: 3 }}>Últimos 100 movimientos administrativos</Text>
                        <TextInput
                          style={[styles.loginInput, { backgroundColor: t.cardBg, borderColor: t.border, color: t.textMain, borderRadius: 10, minHeight: 42, marginTop: 10 }]}
                          placeholder="Buscar integrante o responsable"
                          placeholderTextColor={t.textSub}
                          value={busquedaAuditoria}
                          onChangeText={setBusquedaAuditoria}
                        />
                        <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 6, marginTop: 8 }}>
                          {[
                            { key: "todos", label: "Todos" },
                            { key: "integrante", label: "Integrantes" },
                            { key: "membresia", label: "Membresías" },
                            { key: "invitacion", label: "Invitaciones" },
                          ].map((op) => (
                            <TouchableOpacity key={op.key} onPress={() => setFiltroAuditoriaTipo(op.key)} style={{ borderRadius: 18, paddingHorizontal: 10, paddingVertical: 7, borderWidth: 1, borderColor: filtroAuditoriaTipo === op.key ? t.primary : t.border, backgroundColor: filtroAuditoriaTipo === op.key ? t.primary : t.cardBg }}>
                              <Text style={{ color: filtroAuditoriaTipo === op.key ? "#FFFFFF" : t.textMain, fontSize: 9, fontWeight: "800" }}>{op.label}</Text>
                            </TouchableOpacity>
                          ))}
                        </View>
                        </View>
                        <TouchableOpacity onPress={() => cargarAuditoria()} style={{ backgroundColor: t.primary, borderRadius: 9, paddingHorizontal: 12, paddingVertical: 9 }}>
                          <Text style={{ color: "#FFFFFF", fontSize: 10, fontWeight: "800" }}>Actualizar</Text>
                        </TouchableOpacity>
                      </View>
                      {["propietario","admin"].includes(rolUsuario) && (
                        <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 6, marginBottom: 12 }}>
                          {[
                            { key: "", label: "Todas las sedes" },
                            { key: "general", label: "General" },
                            { key: "norte", label: "Norte" },
                            { key: "sur", label: "Sur" },
                            { key: "occidente", label: "Occidente" },
                          ].map((op) => (
                            <TouchableOpacity key={op.key || "todas"} onPress={() => { setFiltroAuditoriaSede(op.key); cargarAuditoria(op.key); }} style={{ borderRadius: 18, paddingHorizontal: 10, paddingVertical: 7, borderWidth: 1, borderColor: filtroAuditoriaSede === op.key ? t.primary : t.border, backgroundColor: filtroAuditoriaSede === op.key ? t.primary : t.cardBg }}>
                              <Text style={{ color: filtroAuditoriaSede === op.key ? "#FFFFFF" : t.textMain, fontSize: 9, fontWeight: "800" }}>{op.label}</Text>
                            </TouchableOpacity>
                          ))}
                        </View>
                      )}
                      {cargandoAuditoria && <Text style={{ color: t.textSub, fontSize: 11, paddingVertical: 12 }}>Cargando movimientos...</Text>}
                      {!!errorAuditoria && <Text style={{ color: "#DC2626", fontSize: 11, paddingVertical: 10 }}>{errorAuditoria}</Text>}
                      {!cargandoAuditoria && !errorAuditoria && auditoriaFiltrada.length === 0 && (
                        <Text style={{ color: t.textSub, fontSize: 11, paddingVertical: 16, textAlign: "center" }}>Todavía no hay movimientos registrados para este filtro.</Text>
                      )}
                      {auditoriaFiltrada.map((evento) => (
                        <View key={evento.id} style={{ backgroundColor: t.cardBg, borderColor: t.border, borderWidth: 1, borderRadius: 11, padding: 12, marginBottom: 8 }}>
                          <View style={{ flexDirection: "row", justifyContent: "space-between", alignItems: "flex-start", gap: 8 }}>
                            <Text style={{ color: t.primary, fontSize: 10, fontWeight: "900", flex: 1 }}>{String(evento.accion || "movimiento").replace(/_/g, " ").toUpperCase()}</Text>
                            <Text style={{ color: t.textSub, fontSize: 9 }}>{evento.sede_id || "Sin sede"}</Text>
                          </View>
                          <Text style={{ color: t.textMain, fontSize: 12, fontWeight: "800", marginTop: 6 }}>{evento.objetivo_nombre || "Registro administrativo"}</Text>
                          <Text style={{ color: t.textSub, fontSize: 10, marginTop: 4 }}>Por {evento.actor_nombre || "Sistema"}{evento.actor_rol ? " · " + evento.actor_rol : ""}</Text>
                          <Text style={{ color: t.textSub, fontSize: 9, marginTop: 3 }}>{evento.entidad} · {new Date(evento.created_at).toLocaleString("es-CO")}</Text>
                          {(evento.datos_antes || evento.datos_despues) && (
                            <View style={{ marginTop: 8, paddingTop: 8, borderTopWidth: 1, borderTopColor: t.border }}>
                              {!!evento.datos_antes && <Text style={{ color: t.textSub, fontSize: 9, lineHeight: 14 }}>Antes: {JSON.stringify(evento.datos_antes)}</Text>}
                              {!!evento.datos_despues && <Text style={{ color: t.textSub, fontSize: 9, lineHeight: 14, marginTop: 3 }}>Después: {JSON.stringify(evento.datos_despues)}</Text>}
                            </View>
                          )}
                        </View>
                      ))}
                    </View>
                  )}

                </View>
                </View>
              )}

              {pestana === "repertorio" && (
                <>
                  {cancionSeleccionadaDetalle !== null ? (
                    <View style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.border }]}>
                      <TouchableOpacity
                        style={{ backgroundColor: t.bg, paddingHorizontal: 13, paddingVertical: 10, borderRadius: 10, borderWidth: 1, borderColor: t.border, marginBottom: 16, alignSelf: "flex-start" }}
                        onPress={() => { setSemitonos(0); setModoNashville(false); setSeccionCancionActiva(0); setCancionSeleccionadaDetalle(null); }}
                      >
                        <Text style={{ color: t.textMain, fontSize: 12, fontWeight: "bold" }}>← Volver al repertorio</Text>
                      </TouchableOpacity>
                      {puedeGestionarRepertorio && (
                        <TouchableOpacity
                          style={{ backgroundColor: t.primary, paddingHorizontal: 14, paddingVertical: 11, borderRadius: 10, marginBottom: 12, alignSelf: "flex-start" }}
                          onPress={() => {
                            const c = cancionSeleccionadaDetalle;
                            setNuevoTituloCancion(c.titulo || "");
                            setNuevoArtistaCancion(c.artista || "");
                            setNuevoTonoCancion(c.tono || "");
                            setNuevoBpmCancion(String(c.bpm || ""));
                            setNuevoCompasCancion(c.compas || "");
                            setNuevoTipoSetCancion(c.tipoSet || c.tipo_set || "");
                            const partes = [];
                            const patron = /^\[(INTRO(?:DUCCIÓN)?|V\s*\d+|ESTROFA(?:\s*\d+)?|VERSO(?:\s*\d+)?|CORO(?:\s*\d+)?|ESTRIBILLO|PRE[- ]?CORO|POST[- ]?CORO|PUENTE(?:\s*\d+)?|INTERLUDIO|INSTRUMENTAL|FINAL|OUTRO|CODA|VUELTA|VAMP|BREAKDOWN|TAG)\]\s*$/i;
                            const lineasLetra = (c.letra || "").split("\n");
                            let parte = { titulo: "ESTROFA 1", letra: [] };
                            lineasLetra.forEach(linea => { const m = linea.match(patron); if (m) { if (parte.letra.length || partes.length) partes.push(parte); parte = { titulo: m[1].toUpperCase(), letra: [] }; } else parte.letra.push(linea); });
                            if (parte.letra.length || !partes.length) partes.push(parte);
                            setSeccionesEditorCancion(partes.map((p, i) => ({ id: siguienteIdSeccion.current++, titulo: p.titulo || `ESTROFA ${i+1}`, letra: p.letra.join("\n").trim() })));
                            setNuevaLetraCancion(c.letra || "");
                            setEtiquetasActuales(c.etiquetas || []);
                            setIdCancionEditando(c.id);
                            setModoEdicionCancion(true);
                            setMostrarFormularioCancion(true);
                            setMostrarBibliotecaMusical(false);
                            setCancionSeleccionadaDetalle(null);
                          }}
                        >
                          <Text style={{ color: "#FFFFFF", fontWeight: "bold", fontSize: 12 }}>✏️ Editar canción</Text>
                        </TouchableOpacity>
                      )}
                      {puedeGestionarRepertorio && (
                        <TouchableOpacity
                          style={{ backgroundColor: "#B91C1C", paddingHorizontal: 14, paddingVertical: 11, borderRadius: 10, marginBottom: 12, alignSelf: "flex-start" }}
                          onPress={() => eliminarCancionRepertorio(cancionSeleccionadaDetalle.id)}
                        >
                          <Text style={{ color: "#FFFFFF", fontWeight: "bold", fontSize: 12 }}>🗑️ Eliminar canción</Text>
                        </TouchableOpacity>
                      )}
                      <Text style={{ fontSize: 22, fontWeight: "bold", color: t.textMain, marginBottom: 4 }}>{cancionSeleccionadaDetalle.titulo}</Text>
                      <Text style={{ color: t.textSub, fontSize: 13, marginBottom: 12 }}>{cancionSeleccionadaDetalle.artista} • Tono: {transponerTono(cancionSeleccionadaDetalle.tono, semitonos)}</Text>
                      <View style={{ flexDirection: "row", flexWrap: "wrap", marginBottom: 12 }}>
                        <TouchableOpacity onPress={() => setSemitonos(v => v - 1)} style={{ backgroundColor: t.bg, padding: 9, borderRadius: 6, borderWidth: 1, borderColor: t.border, marginRight: 8, marginBottom: 8 }}>
                          <Text style={{ color: t.textMain, fontWeight: "bold" }}>− Tono</Text>
                        </TouchableOpacity>
                        <TouchableOpacity onPress={() => setSemitonos(v => v + 1)} style={{ backgroundColor: t.bg, padding: 9, borderRadius: 6, borderWidth: 1, borderColor: t.border, marginRight: 8, marginBottom: 8 }}>
                          <Text style={{ color: t.textMain, fontWeight: "bold" }}>+ Tono</Text>
                        </TouchableOpacity>
                        <TouchableOpacity onPress={() => setModoNashville(v => !v)} style={{ backgroundColor: t.bg, padding: 9, borderRadius: 6, borderWidth: 1, borderColor: t.border, marginRight: 8, marginBottom: 8 }}>
                          <Text style={{ color: t.textMain, fontWeight: "bold" }}>{modoNashville ? "Ver acordes" : "Nashville"}</Text>
                        </TouchableOpacity>
                        <TouchableOpacity onPress={() => { setSemitonos(0); setModoNashville(false); }} style={{ backgroundColor: t.bg, padding: 9, borderRadius: 6, borderWidth: 1, borderColor: t.border, marginBottom: 8 }}>
                          <Text style={{ color: t.textMain, fontWeight: "bold" }}>Original</Text>
                        </TouchableOpacity>
                      </View>
                      {(() => {
                        const letraVista = modoNashville
                          ? convertirANashville(transponerLetra(cancionSeleccionadaDetalle.letra || "", semitonos), transponerTono(cancionSeleccionadaDetalle.tono, semitonos))
                          : transponerLetra(cancionSeleccionadaDetalle.letra || "", semitonos);
                        const lineas = letraVista.split("\n");
                        const secciones = [];
                        let actual = { titulo: "Canción completa", lineas: [] };
                        const encabezado = /^\s*\[(INTRO(?:DUCCIÓN)?|V\s*\d+|ESTROFA(?:\s*\d+)?|VERSO(?:\s*\d+)?|CORO(?:\s*\d+)?|ESTRIBILLO|PRE[- ]?CORO|POST[- ]?CORO|PUENTE(?:\s*\d+)?|INTERLUDIO|INSTRUMENTAL|FINAL|OUTRO|CODA|VUELTA|VAMP|BREAKDOWN|TAG)\]\s*$/i;
                        lineas.forEach(linea => { const match = linea.match(encabezado); if (match) { if (actual.lineas.length) secciones.push(actual); actual = { titulo: match[1].replace(/\s+/g, " ").toUpperCase(), lineas: [] }; } else actual.lineas.push(linea); });
                        if (actual.lineas.length || secciones.length === 0) secciones.push(actual);
                        const abreviatura = (titulo, i) => {
                          const t = titulo.toUpperCase();
                          if (/^(ESTROFA|VERSO|V)\s*(\d+)?$/.test(t)) return `V${(t.match(/\d+/) || [i+1])[0]}`;
                          if (/CORO|ESTRIBILLO/.test(t)) return "C";
                          if (/PRE/.test(t)) return "PC";
                          if (/POST/.test(t)) return "PoC";
                          if (/PUENTE/.test(t)) return "P";
                          if (/INTRO/.test(t)) return "IN";
                          if (/INTERLUDIO/.test(t)) return "INT";
                          if (/INSTRUMENTAL/.test(t)) return "I";
                          if (/OUTRO/.test(t)) return "O";
                          if (/FINAL/.test(t)) return "F";
                          if (/CODA/.test(t)) return "T";
                          if (/VUELTA/.test(t)) return "Vu";
                          if (/VAMP/.test(t)) return "Va";
                          if (/BREAKDOWN/.test(t)) return "BD";
                          return t.slice(0, 3);
                        };
                        return <>
                          {secciones.length > 1 && <ScrollView horizontal showsHorizontalScrollIndicator={false} style={{ marginBottom: 12 }} contentContainerStyle={{ gap: 7, paddingVertical: 3 }}>
                            {secciones.map((s, i) => <TouchableOpacity key={i} onPress={() => scrollLetraRef.current?.scrollTo({ y: posicionesSeccionesRef.current[i] || 0, animated: true })} style={{ backgroundColor: i === seccionCancionActiva ? t.primary : t.cardBg, borderColor: i === seccionCancionActiva ? t.primary : t.border, borderWidth: 1, borderRadius: 22, paddingHorizontal: 12, paddingVertical: 8 }}>
                              <Text style={{ color: i === seccionCancionActiva ? "#FFFFFF" : t.textMain, fontSize: 12, fontWeight: "900" }}>{abreviatura(s.titulo, i)}</Text>
                            </TouchableOpacity>)}
                          </ScrollView>}
                          <ScrollView ref={scrollLetraRef} nestedScrollEnabled showsVerticalScrollIndicator style={{ maxHeight: 620, backgroundColor: t.bg, borderRadius: 12, borderWidth: 1, borderColor: t.border }} onScroll={e => { const y = e.nativeEvent.contentOffset.y; let active = 0; secciones.forEach((_, i) => { if ((posicionesSeccionesRef.current[i] || 0) <= y + 35) active = i; }); if (active !== seccionCancionActiva) setSeccionCancionActiva(active); }} scrollEventThrottle={100}>
                            {secciones.map((s, index) => <View key={index} onLayout={e => { posicionesSeccionesRef.current[index] = e.nativeEvent.layout.y; }}>
                              <View style={{ flexDirection: "row", alignItems: "center", alignSelf: "flex-start", backgroundColor: index === 0 ? "#A5E9FA" : /CORO|ESTRIBILLO/.test(s.titulo) ? "#FFC3AE" : t.primary, borderRadius: 22, paddingHorizontal: 10, paddingVertical: 5, marginTop: index === 0 ? 8 : 14, marginBottom: 8, marginLeft: 12 }}>
                                <View style={{ width: 25, height: 25, borderRadius: 14, backgroundColor: "#17191D", alignItems: "center", justifyContent: "center", marginRight: 7 }}><Text style={{ color: "#FFFFFF", fontSize: 10, fontWeight: "900" }}>{abreviatura(s.titulo, index)}</Text></View>
                                <Text style={{ color: "#15171B", fontSize: 12, fontWeight: "900" }}>{s.titulo}</Text>
                              </View>
                              <View style={{ paddingHorizontal: 13, paddingBottom: 10 }}>
                                {s.lineas.map((linea, i) => { const acordes = [...linea.matchAll(/\[([^\]]+)\]/g)].map(m => m[1]); const texto = linea.replace(/\[([^\]]+)\]/g, "").trim(); if (!linea.trim()) return <View key={i} style={{ height: 9 }} />; return <View key={i} style={{ marginBottom: 7 }}>{acordes.length > 0 && <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 18, marginLeft: 4, marginBottom: 1 }}>{acordes.map((acorde, j) => <Text key={j} style={{ color: t.primary, fontSize: 15, fontWeight: "900", minWidth: 22 }}>{acorde}</Text>)}</View>}{!!texto && <Text style={{ color: t.textMain, fontSize: 16, lineHeight: 25 }}>{texto}</Text>}</View>; })}
                              </View>
                            </View>)}
                          </ScrollView>
                        </>;
                      })()}
                    </View>
                  ) : (
                    <>
                    {puedeAgregarCancion && (
                      <View style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.border, marginBottom: 12, borderWidth: 1, borderRadius: 16, padding: 17 }]}>
                        <TouchableOpacity onPress={() => { if (mostrarFormularioCancion) cancelarFormularioCancion(); else setMostrarFormularioCancion(true); }} style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginBottom: mostrarFormularioCancion ? 14 : 0, paddingVertical: 4 }}>
                          <Text style={[styles.cardTitle, { color: t.textMain, fontSize: 16 }]}>{modoEdicionCancion ? "✏️ Editar canción" : "＋ Agregar nueva canción"}</Text>
                          <Text style={{ color: t.primary, fontSize: 18, fontWeight: "900" }}>{mostrarFormularioCancion ? "−" : "+"}</Text>
                        </TouchableOpacity>
                        {mostrarFormularioCancion && <>
                        <TextInput style={[styles.loginInput, { backgroundColor: t.bg, borderColor: t.border, color: t.textMain, marginBottom: 10, borderRadius: 11, minHeight: 46, paddingHorizontal: 13 }]} placeholder="Título de la canción" placeholderTextColor={t.textSub} value={nuevoTituloCancion} onChangeText={setNuevoTituloCancion} />
                        <TextInput style={[styles.loginInput, { backgroundColor: t.bg, borderColor: t.border, color: t.textMain, marginBottom: 10, borderRadius: 11, minHeight: 46, paddingHorizontal: 13 }]} placeholder="Artista o autor" placeholderTextColor={t.textSub} value={nuevoArtistaCancion} onChangeText={setNuevoArtistaCancion} />
                        <View style={{ flexDirection: esMovil ? "column" : "row", gap: 8, width: "100%" }}>
                          <TextInput style={[styles.loginInput, { flex: 1, width: esMovil ? "100%" : undefined, backgroundColor: t.bg, borderColor: t.border, color: t.textMain, marginBottom: 10, borderRadius: 11, minHeight: 44, paddingHorizontal: 13 }]} placeholder="Tono (opcional)" placeholderTextColor={t.textSub} value={nuevoTonoCancion} onChangeText={setNuevoTonoCancion} />
                          <TextInput style={[styles.loginInput, { flex: 1, width: esMovil ? "100%" : undefined, backgroundColor: t.bg, borderColor: t.border, color: t.textMain, marginBottom: 10, borderRadius: 11, minHeight: 44, paddingHorizontal: 13 }]} placeholder="BPM (opcional)" placeholderTextColor={t.textSub} keyboardType="numeric" value={nuevoBpmCancion} onChangeText={setNuevoBpmCancion} />
                        </View>
                         <Text style={[styles.inputLabel, { color: t.textMain }]}>Compás · opcional</Text>
                         <View style={{ flexDirection: "row", gap: 8, marginBottom: 10 }}>
                           {["2/4", "3/4", "4/4", "6/8"].map(compas => (
                             <TouchableOpacity
                               key={compas}
                               onPress={() => setNuevoCompasCancion(compas)}
                               style={{ flex: 1, padding: 10, borderRadius: 9, borderWidth: 1, borderColor: nuevoCompasCancion === compas ? t.primary : t.border, backgroundColor: nuevoCompasCancion === compas ? t.primary : t.bg }}
                             >
                               <Text style={{ color: nuevoCompasCancion === compas ? "#FFF" : t.textMain, textAlign: "center", fontWeight: "bold" }}>{compas}</Text>
                             </TouchableOpacity>
                           ))}
                           <TouchableOpacity onPress={() => setNuevoCompasCancion("")} style={{ paddingHorizontal: 10, justifyContent: "center", borderRadius: 9, borderWidth: 1, borderColor: !nuevoCompasCancion ? t.primary : t.border, backgroundColor: !nuevoCompasCancion ? t.primary : t.bg }}><Text style={{ color: !nuevoCompasCancion ? "#FFF" : t.textMain, fontSize: 11, fontWeight: "700" }}>Sin definir</Text></TouchableOpacity>
                        </View>
                        <Text style={[styles.inputLabel, { color: t.textMain }]}>Tipo de set · opcional</Text>
                        <View style={{ flexDirection: "row", gap: 8, marginBottom: 10 }}>
                          {[{key:"lenta",label:"🕯️ Lentas"},{key:"rapida",label:"⚡ Rápidas"}].map(op => (
                            <TouchableOpacity key={op.key} onPress={() => setNuevoTipoSetCancion(op.key)} style={{ flex: 1, padding: 12, borderRadius: 10, minHeight: 44, borderWidth: 1, borderColor: nuevoTipoSetCancion === op.key ? t.primary : t.border, backgroundColor: nuevoTipoSetCancion === op.key ? t.primary : t.bg }}>
                              <Text style={{ color: nuevoTipoSetCancion === op.key ? "#FFF" : t.textMain, textAlign: "center", fontWeight: "bold" }}>{op.label}</Text>
                            </TouchableOpacity>
                          ))}
                        </View>
                        <View style={{ marginTop: 8, marginBottom: 12 }}>
                          <Text style={[styles.inputLabel, { color: t.textMain, marginBottom: 8 }]}>Estructura de la canción · agrega y ordena sus secciones</Text>
                          <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 7, marginBottom: 12 }}>
                            {["ESTROFA","CORO","PUENTE","INTRO","OUTRO","FINAL","INSTRUMENTAL","INTERLUDIO","CODA","VUELTA","VAMP","ESTRIBILLO","PRE-CORO","POST-CORO","BREAKDOWN"].map(tipo => (
                              <TouchableOpacity key={tipo} onPress={() => { const n = seccionesEditorCancion.filter(s => s.titulo.toUpperCase().startsWith(tipo)).length + 1; const titulo = tipo === "ESTROFA" ? `ESTROFA ${n}` : n > 1 ? `${tipo} ${n}` : tipo; setSeccionesEditorCancion(prev => [...prev, { id: siguienteIdSeccion.current++, titulo, letra: "" }]); }} style={{ backgroundColor: t.bg, borderColor: t.border, borderWidth: 1, borderRadius: 18, paddingHorizontal: 11, paddingVertical: 8 }}>
                                <Text style={{ color: t.textMain, fontSize: 11, fontWeight: "800" }}>＋ {tipo}</Text>
                              </TouchableOpacity>
                            ))}
                          </View>
                          {seccionesEditorCancion.map((seccion, index) => (
                            <View key={seccion.id} style={{ backgroundColor: t.bg, borderColor: t.border, borderWidth: 1, borderRadius: 12, padding: 11, marginBottom: 9 }}>
                              <View style={{ flexDirection: "row", alignItems: "center", gap: 6, marginBottom: 8 }}>
                                <TextInput value={seccion.titulo} onChangeText={v => setSeccionesEditorCancion(prev => prev.map(s => s.id === seccion.id ? { ...s, titulo: v } : s))} placeholder="Nombre de sección" placeholderTextColor={t.textSub} style={{ flex: 1, color: t.textMain, fontWeight: "900", borderBottomWidth: 1, borderBottomColor: t.border, paddingVertical: 6 }} />
                                <TouchableOpacity disabled={index === 0} onPress={() => setSeccionesEditorCancion(prev => { const next = [...prev]; [next[index-1], next[index]] = [next[index], next[index-1]]; return next; })} style={{ padding: 7, opacity: index === 0 ? 0.3 : 1 }}><Text style={{ color: t.textMain, fontWeight: "900" }}>↑</Text></TouchableOpacity>
                                <TouchableOpacity disabled={index === seccionesEditorCancion.length-1} onPress={() => setSeccionesEditorCancion(prev => { const next = [...prev]; [next[index+1], next[index]] = [next[index], next[index+1]]; return next; })} style={{ padding: 7, opacity: index === seccionesEditorCancion.length-1 ? 0.3 : 1 }}><Text style={{ color: t.textMain, fontWeight: "900" }}>↓</Text></TouchableOpacity>
                                <TouchableOpacity disabled={seccionesEditorCancion.length === 1} onPress={() => setSeccionesEditorCancion(prev => prev.filter(s => s.id !== seccion.id))} style={{ padding: 7, opacity: seccionesEditorCancion.length === 1 ? 0.3 : 1 }}><Text style={{ color: "#F87171", fontWeight: "900" }}>✕</Text></TouchableOpacity>
                              </View>
                              <TextInput style={{ color: t.textMain, minHeight: esMovil ? 280 : 360, height: esMovil ? 280 : 360, textAlignVertical: "top", padding: 14, borderRadius: 9, backgroundColor: t.cardBg, fontSize: 14, lineHeight: 22 }} placeholder="Escribe la letra y coloca los acordes así: [C] [G] [Am]..." placeholderTextColor={t.textSub} multiline value={seccion.letra} onChangeText={v => setSeccionesEditorCancion(prev => prev.map(s => s.id === seccion.id ? { ...s, letra: v } : s))} />
                            </View>
                          ))}
                        </View>
                        <View style={{ flexDirection: esMovil ? "column" : "row", gap: 9, marginTop: 4 }}>
                          <TouchableOpacity style={[styles.loginButton, { backgroundColor: t.primary, flex: 1 }]} onPress={guardarOActualizarCancion}>
                            <Text style={styles.loginButtonText}>{modoEdicionCancion ? "Guardar cambios" : "Crear canción"}</Text>
                          </TouchableOpacity>
                          <TouchableOpacity onPress={cancelarFormularioCancion} style={{ flex: 1, minHeight: 46, paddingVertical: 13, paddingHorizontal: 16, borderRadius: 11, borderWidth: 1, borderColor: t.border, backgroundColor: t.bg, alignItems: "center", justifyContent: "center" }}>
                            <Text style={{ color: t.textMain, fontWeight: "900", fontSize: 12 }}>Cancelar</Text>
                          </TouchableOpacity>
                        </View>
                        </>}
                      </View>
                    )}
                    <View style={[styles.card, { backgroundColor: t.cardBg, borderColor: t.border, padding: esMovil ? 13 : 19 }]}>
                      <TouchableOpacity onPress={() => setMostrarBibliotecaMusical(v => !v)} style={{ marginBottom: mostrarBibliotecaMusical ? 15 : 0, flexDirection: "row", alignItems: "center", justifyContent: "space-between", paddingVertical: 5 }}>
                        <View>
                          <Text style={{ color: t.textMain, fontSize: 20, fontWeight: "900", marginBottom: 4 }}>Biblioteca musical</Text>
                          <Text style={{ color: t.textSub, fontSize: 12 }}>Canciones de {sedeActual.nombre} · {repertorio.length} en total</Text>
                        </View>
                        <Text style={{ color: t.primary, fontSize: 20, fontWeight: "900" }}>{mostrarBibliotecaMusical ? "−" : "+"}</Text>
                      </TouchableOpacity>
                      {mostrarBibliotecaMusical && <>
                      <TextInput value={busquedaRepertorio} onChangeText={setBusquedaRepertorio} placeholder="Buscar canción o artista..." placeholderTextColor={t.textSub} style={{ backgroundColor: t.bg, borderColor: t.border, borderWidth: 1, borderRadius: 12, minHeight: 46, paddingHorizontal: 14, color: t.textMain, marginBottom: 12 }} />
                      <View style={{ flexDirection: "row", gap: 8, marginBottom: 15 }}>
                        {[{ key: "todos", label: "Todas" }, { key: "lenta", label: "🕯️ Lentas" }, { key: "rapida", label: "⚡ Rápidas" }].map(op => (
                          <TouchableOpacity key={op.key} onPress={() => setFiltroTipoRepertorio(op.key)} style={{ flex: 1, paddingVertical: 10, paddingHorizontal: 5, borderRadius: 10, borderWidth: 1, borderColor: filtroTipoRepertorio === op.key ? t.primary : t.border, backgroundColor: filtroTipoRepertorio === op.key ? t.primary : t.bg }}>
                            <Text style={{ color: filtroTipoRepertorio === op.key ? "#FFFFFF" : t.textMain, textAlign: "center", fontWeight: "800", fontSize: 11 }}>{op.label}</Text>
                          </TouchableOpacity>
                        ))}
                      </View>
                      <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 7, marginBottom: 14 }}>
                        {obtenerTonalidadesRepertorio(repertorio).map(nota => {
                          const cantidad = repertorio.filter(c => normalizarTonalidad(c.tono) === nota).length;
                          return <TouchableOpacity key={nota} onPress={() => setNotasRepertorioAbiertas(actual => ({ ...actual, [nota]: !actual[nota] }))} style={{ paddingHorizontal: 10, paddingVertical: 7, borderRadius: 20, backgroundColor: notasRepertorioAbiertas[nota] ? t.primary : t.bg, borderWidth: 1, borderColor: notasRepertorioAbiertas[nota] ? t.primary : t.border }}>
                            <Text style={{ color: notasRepertorioAbiertas[nota] ? "#FFFFFF" : t.textMain, fontSize: 11, fontWeight: "800" }}>{nota} · {cantidad}</Text>
                          </TouchableOpacity>;
                        })}
                        {(() => {
                          const cantidadOtras = repertorio.filter(c => !normalizarTonalidad(c.tono)).length;
                          return <TouchableOpacity onPress={() => setNotasRepertorioAbiertas(actual => ({ ...actual, Otras: !actual.Otras }))} style={{ paddingHorizontal: 10, paddingVertical: 7, borderRadius: 20, backgroundColor: notasRepertorioAbiertas.Otras ? t.primary : t.bg, borderWidth: 1, borderColor: notasRepertorioAbiertas.Otras ? t.primary : t.border }}>
                            <Text style={{ color: notasRepertorioAbiertas.Otras ? "#FFFFFF" : t.textMain, fontSize: 11, fontWeight: "800" }}>Otras · {cantidadOtras}</Text>
                          </TouchableOpacity>;
                        })()}
                      </View>
                      {obtenerTonalidadesRepertorio(repertorio).map((nota) => {
                         const cancionesNota = repertorio.filter((c) => {
                           const textoBusqueda = busquedaRepertorio.trim().toLowerCase();
                           const coincideTexto = !textoBusqueda || String(c.titulo || "").toLowerCase().includes(textoBusqueda) || String(c.artista || "").toLowerCase().includes(textoBusqueda);
                           const tipo = String(c.tipoSet || c.tipo_set || "").toLowerCase();
                           const coincideTipo = filtroTipoRepertorio === "todos" || tipo === filtroTipoRepertorio;
                           if (!coincideTexto || !coincideTipo) return false;
                           return normalizarTonalidad(c.tono) === nota;
                         });
                         if (!cancionesNota.length) return null;
                         const abierta = !!busquedaRepertorio.trim() || !!notasRepertorioAbiertas[nota];
                         return (
                           <View key={nota} style={{ marginBottom: 8 }}>
                             <TouchableOpacity
                               onPress={() => setNotasRepertorioAbiertas(actual => ({ ...actual, [nota]: !actual[nota] }))}
                               style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", padding: 12, borderRadius: 9, backgroundColor: t.bg, borderWidth: 1, borderColor: t.border }}
                             >
                               <Text style={{ color: t.textMain, fontWeight: "bold", fontSize: 13 }}>{nota} ({cancionesNota.length})</Text>
                               <Text style={{ color: t.primary, fontWeight: "bold" }}>{abierta ? "▲" : "▼"}</Text>
                             </TouchableOpacity>
                             {abierta && (
                               <View style={{ marginTop: 7 }}>
                                 {cancionesNota.map((c) => (
                        <TouchableOpacity
                          key={c.id}
                          style={[styles.repertorioItemRowPro, { borderBottomColor: t.border, backgroundColor: t.bg, borderRadius: 12, marginBottom: 8, paddingHorizontal: 12, paddingVertical: 8, borderWidth: 1, borderColor: t.border }]}
                          onPress={() => { setSemitonos(0); setModoNashville(false); setSeccionCancionActiva(0); setCancionSeleccionadaDetalle(c); }}
                        >
                          <View style={{ flex: 1, paddingVertical: 6, paddingRight: 10 }}>
                            <Text style={{ color: t.textMain, fontSize: 15, fontWeight: "bold", marginBottom: 4 }}>{c.titulo}</Text>
                            <Text style={{ color: t.textSub, fontSize: 12 }}>{c.artista || "Sin artista"}</Text>
                            <Text style={{ color: t.textSub, fontSize: 10, marginTop: 5 }}>
                              {[c.bpm ? `${c.bpm} BPM` : "Sin BPM", `Compás ${c.compas || "Sin definir"}`, (c.tipoSet || c.tipo_set) ? ((c.tipoSet || c.tipo_set).toLowerCase() === "rapida" ? "Rápida" : "Lenta") : null].filter(Boolean).join(" · ")}
                            </Text>
                          </View>
                          <View style={{ alignItems: "center", gap: 4 }}>
                            <View style={{ backgroundColor: t.primary, width: 40, height: 40, borderRadius: 11, justifyContent: "center", alignItems: "center" }}>
                              <Text style={{ color: "#FFFFFF", fontWeight: "bold", fontSize: 13 }}>{c.tono || "—"}</Text>
                            </View>
                            <Text style={{ color: t.textSub, fontSize: 9, fontWeight: "700" }}>TONO</Text>
                          </View>
                        </TouchableOpacity>
                      ))}
                               </View>
                             )}
                           </View>
                         );
                       })}
                      {(() => {
                        const cancionesSinTono = repertorio.filter(c => {
                          const textoBusqueda = busquedaRepertorio.trim().toLowerCase();
                          const coincideTexto = !textoBusqueda || String(c.titulo || "").toLowerCase().includes(textoBusqueda) || String(c.artista || "").toLowerCase().includes(textoBusqueda);
                          const tipo = String(c.tipoSet || c.tipo_set || "").toLowerCase();
                          const coincideTipo = filtroTipoRepertorio === "todos" || tipo === filtroTipoRepertorio;
                          return !normalizarTonalidad(c.tono) && coincideTexto && coincideTipo;
                        });
                        if (!cancionesSinTono.length) return null;
                        const abierta = !!busquedaRepertorio.trim() || !!notasRepertorioAbiertas.Otras;
                        return <View style={{ marginBottom: 8 }}>
                          <TouchableOpacity onPress={() => setNotasRepertorioAbiertas(actual => ({ ...actual, Otras: !actual.Otras }))} style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", padding: 12, borderRadius: 9, backgroundColor: t.bg, borderWidth: 1, borderColor: t.border }}>
                            <Text style={{ color: t.textMain, fontWeight: "bold", fontSize: 13 }}>Otras ({cancionesSinTono.length})</Text>
                            <Text style={{ color: t.primary, fontWeight: "bold" }}>{abierta ? "▲" : "▼"}</Text>
                          </TouchableOpacity>
                          {abierta && <View style={{ marginTop: 7 }}>
                            {cancionesSinTono.map(c => <TouchableOpacity key={c.id} style={[styles.repertorioItemRowPro, { borderBottomColor: t.border, backgroundColor: t.bg, borderRadius: 12, marginBottom: 8, paddingHorizontal: 12, paddingVertical: 8, borderWidth: 1, borderColor: t.border }]} onPress={() => { setSemitonos(0); setModoNashville(false); setSeccionCancionActiva(0); setCancionSeleccionadaDetalle(c); }}>
                              <View style={{ flex: 1, paddingVertical: 6, paddingRight: 10 }}>
                                <Text style={{ color: t.textMain, fontSize: 15, fontWeight: "bold", marginBottom: 4 }}>{c.titulo}</Text>
                                <Text style={{ color: t.textSub, fontSize: 12 }}>{c.artista || "Sin artista"}</Text>
                                <Text style={{ color: t.textSub, fontSize: 10, marginTop: 5 }}>{[c.bpm ? `${c.bpm} BPM` : "Sin BPM", `Compás ${c.compas || "Sin definir"}`, (c.tipoSet || c.tipo_set) ? ((c.tipoSet || c.tipo_set).toLowerCase() === "rapida" ? "Rápida" : "Lenta") : null].filter(Boolean).join(" · ")}</Text>
                              </View>
                              <View style={{ alignItems: "center", gap: 4 }}>
                                <View style={{ backgroundColor: t.bg, width: 40, height: 40, borderRadius: 11, justifyContent: "center", alignItems: "center", borderWidth: 1, borderColor: t.border }}>
                                  <Text style={{ color: t.textSub, fontWeight: "bold", fontSize: 13 }}>—</Text>
                                </View>
                                <Text style={{ color: t.textSub, fontSize: 9, fontWeight: "700" }}>SIN TONO</Text>
                              </View>
                            </TouchableOpacity>)}
                          </View>}
                        </View>;
                      })()}
                      </>}
                    </View>
                    </>
                  )}
                </>
              )}
            </View>
          </ScrollView>

          {!esEscritorio && (
          <View style={[styles.tabBar, esMovil && styles.tabBarMobile, esTablet && styles.tabBarTablet, { backgroundColor: t.cardBg, borderTopColor: t.border }]}>
            {[
              { key: "inicio", label: "🏠 Inicio" },
              { key: "chat", label: "💬 Chat" },
              { key: "eventos", label: "📅 Eventos" },
              { key: "repertorio", label: "🎵 Repertorio" },
              { key: "ajustes", label: "⚙ Ajustes" },
            ].map((tab) => (
              <TouchableOpacity
                key={tab.key}
                style={[styles.tabItem, (esMovil || esTablet) && styles.tabItemCompact, pestana === tab.key && { backgroundColor: t.bg, borderRadius: 12, marginHorizontal: 2, marginVertical: 3 }]}
                onPress={() => { setPestana(tab.key); setCancionSeleccionadaDetalle(null); if (tab.key === "chat") setMostrarDetalleChatMovil(false); }}
              >
                <Text style={[styles.tabText, (esMovil || esTablet) && styles.tabTextCompact, { color: t.textSub }, pestana === tab.key && { color: t.textMain, fontWeight: "bold" }]} numberOfLines={1}>
                  {tab.label}
                </Text>
              </TouchableOpacity>
            ))}
          </View>
          )}
          </View>
        </View>
      )}
        </>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, width: "100%", height: "100%", minHeight: "100vh" },
  loginContainer: { flex: 1, justifyContent: "center", alignItems: "center", padding: 24, width: "100%", minHeight: "100vh", backgroundColor: "#070B19" },
  loginCard: { width: "100%", maxWidth: 480, padding: 36, borderRadius: 30, borderWidth: 1, shadowColor: "#7867FF", shadowOpacity: 0.34, shadowRadius: 46, shadowOffset: { width: 0, height: 18 }, elevation: 16 },
  loginTitle: { fontSize: 38, fontWeight: "900", textAlign: "center", marginBottom: 10, letterSpacing: 1.5 },
  loginSubtitle: { fontSize: 14, textAlign: "center", marginBottom: 26, lineHeight: 22 },
  loginInput: { borderWidth: 1, paddingHorizontal: 16, paddingVertical: 14, borderRadius: 14, marginBottom: 14, fontSize: 15, minHeight: 54, shadowColor: "#4F6BFF", shadowOpacity: 0.08, shadowRadius: 10, shadowOffset: { width: 0, height: 3 }, elevation: 1 },
  loginButton: { paddingVertical: 16, paddingHorizontal: 22, borderRadius: 15, alignItems: "center", minHeight: 54, justifyContent: "center", shadowColor: "#7567FF", shadowOpacity: 0.3, shadowRadius: 18, shadowOffset: { width: 0, height: 7 }, elevation: 6 },
  loginButtonText: { color: "#FFFFFF", fontWeight: "bold", fontSize: 16 },
  header: { position: "relative", zIndex: 10030, elevation: 10030, paddingHorizontal: 24, paddingTop: 20, paddingBottom: 18, borderBottomWidth: 1, width: "100%" },
  headerMobile: { paddingHorizontal: 12, paddingTop: 10, paddingBottom: 10 },
  headerTablet: { paddingHorizontal: 18, paddingTop: 14, paddingBottom: 13 },
  headerTopRow: { flexDirection: "row", justifyContent: "space-between", alignItems: "center", flexWrap: "wrap", gap: 12 },
  headerTitle: { fontSize: 23, fontWeight: "900", letterSpacing: 0.2 },
  headerSubtitle: { fontSize: 12, marginTop: 5 },
  headerActions: { flexDirection: "row", gap: 8, alignItems: "center" },
  logoutBtn: { backgroundColor: "#DC2626", paddingVertical: 8, paddingHorizontal: 12, borderRadius: 9, minHeight: 34, justifyContent: "center" },
  logoutBtnText: { color: "#FFFFFF", fontWeight: "700", fontSize: 12 },
  content: { flex: 1, padding: 26, width: "100%" },
  contentMobile: { padding: 12 },
  contentTablet: { padding: 20 },
  mainWrapper: { width: "100%", maxWidth: 1440, alignSelf: "center" },
  mainWrapperMobile: { maxWidth: 560 },
  mainWrapperTablet: { maxWidth: 1040 },
  card: { padding: 22, borderRadius: 20, borderWidth: 1, marginBottom: 20, width: "100%", shadowColor: "#18213B", shadowOpacity: 0.06, shadowRadius: 18, shadowOffset: { width: 0, height: 7 }, elevation: 2 },
  cardTitle: { fontSize: 19, fontWeight: "900", marginBottom: 16, letterSpacing: 0.1 },
  welcomeBanner: { padding: 26, borderRadius: 24, marginBottom: 20, width: "100%", shadowColor: "#000000", shadowOpacity: 0.2, shadowRadius: 18, shadowOffset: { width: 0, height: 8 }, elevation: 5 },
  welcomeTitle: { color: "#FFFFFF", fontSize: 19, fontWeight: "bold", marginBottom: 8 },
  welcomeBannerText: { color: "#E2E8F0", fontSize: 14, fontStyle: "italic" },
  inputLabel: { fontSize: 12, marginBottom: 6, fontWeight: "600" },
  monthsRow: { flexDirection: "row", gap: 6, marginBottom: 8, width: "100%" },
  monthTab: { flex: 1, paddingVertical: 9, paddingHorizontal: 3, alignItems: "center", borderRadius: 10, borderWidth: 1, minHeight: 38, justifyContent: "center" },
  monthText: { fontSize: 12, fontWeight: "600" },
  monthTextActive: { color: "#FFFFFF", fontWeight: "bold" },
  
  calendarCard: { padding: 20, borderRadius: 22, borderWidth: 1, marginBottom: 22, width: "100%", maxWidth: 500, alignSelf: "center", alignItems: "center" },
  calendarHeaderTitle: { fontSize: 18, fontWeight: "900", textAlign: "center", marginBottom: 14 },
  weekHeaderRow: { flexDirection: "row", justifyContent: "space-around", width: "100%", marginBottom: 3 },
  weekHeaderText: { fontSize: 12, fontWeight: "700", width: "14.2857%", textAlign: "center", paddingVertical: 6 },
  daysGrid: { flexDirection: "row", flexWrap: "wrap", justifyContent: "flex-start", width: "100%" },
  dayCell: { width: "14.2857%", aspectRatio: 1, justifyContent: "center", alignItems: "center", borderRadius: 10, borderWidth: 1, marginBottom: 4, position: "relative" },
  dayCellEmpty: { width: "14.2857%", aspectRatio: 1, marginBottom: 4 },
  dayText: { fontSize: 13, fontWeight: "700" },
  dayTextSelected: { color: "#FFFFFF", fontWeight: "bold" },

  serviceSectionHeader: { flexDirection: "row", justifyContent: "space-between", alignItems: "center", flexWrap: "wrap", gap: 10, marginBottom: 14, width: "100%" },
  serviceSectionTitle: { fontSize: 16, fontWeight: "800", flex: 1 },
  programBtn: { paddingVertical: 11, paddingHorizontal: 14, borderRadius: 10, minHeight: 42, justifyContent: "center" },
  programBtnText: { color: "#FFFFFF", fontSize: 13, fontWeight: "700" },
  eventCardHeaderRow: { flexDirection: "row", justifyContent: "space-between", alignItems: "center", marginBottom: 4 },
  eventMainTitle: { fontSize: 18, fontWeight: "900" },
  editServiceBtn: { backgroundColor: "#3B82F6", paddingVertical: 2, paddingHorizontal: 6, borderRadius: 4 },
  deleteServiceBtn: { backgroundColor: "#EF4444", paddingVertical: 2, paddingHorizontal: 6, borderRadius: 4 },
  repertorioItemRowPro: { flexDirection: "row", justifyContent: "space-between", alignItems: "center", paddingVertical: 17, paddingHorizontal: 18, borderRadius: 16, borderWidth: 1, marginBottom: 12 },
  tabBar: { position: Platform.OS === "web" ? "fixed" : "absolute", bottom: 0, left: 0, right: 0, flexShrink: 0, zIndex: 100, elevation: 20, flexDirection: "row", minHeight: 82, borderTopWidth: 1, paddingHorizontal: 10, paddingTop: 9, paddingBottom: Platform.OS === "web" ? 9 : 13 },
  tabBarMobile: { minHeight: 62, paddingHorizontal: 3, paddingTop: 4, paddingBottom: Platform.OS === "web" ? 4 : 8 },
  tabBarTablet: { minHeight: 70, paddingHorizontal: 6, paddingTop: 6, paddingBottom: 7 },
  tabItem: { flex: 1, minWidth: 0, justifyContent: "center", alignItems: "center", paddingHorizontal: 5, paddingVertical: 11, minHeight: 58, borderRadius: 15 },
  tabItemCompact: { paddingHorizontal: 1, paddingVertical: 5, minHeight: 48 },
  tabText: { fontSize: 12, textAlign: "center", fontWeight: "800", letterSpacing: 0.1 },
  tabTextCompact: { fontSize: 10, letterSpacing: 0, includeFontPadding: false },
  memberCard: { padding: 19, borderRadius: 20, borderWidth: 1, marginBottom: 15, shadowColor: "#000000", shadowOpacity: 0.1, shadowRadius: 12, shadowOffset: { width: 0, height: 5 }, elevation: 2 },
  memberHeaderRow: { flexDirection: "row", justifyContent: "space-between", alignItems: "center", marginBottom: 4 },
  memberTitle: { fontSize: 15, fontWeight: "bold" },
  whatsappBtn: { backgroundColor: "#22C55E", padding: 12, borderRadius: 8, alignItems: "center" },
  postulateBtn: { backgroundColor: "#F97316", padding: 12, borderRadius: 8, alignItems: "center" },
  actionBtnText: { color: "#FFFFFF", fontWeight: "bold", fontSize: 14 },
  postulateRoleOption: { padding: 12, borderRadius: 8, borderWidth: 1, marginBottom: 8, alignItems: "center" },
  
  teleprompterContainer: { flex: 1, width: "100%", height: "100%", minHeight: "100vh", padding: 8 },
  teleprompterTopBar: { flexDirection: "row", justifyContent: "space-between", alignItems: "center", marginBottom: 6, borderBottomWidth: 1, borderBottomColor: "#1E293B", paddingBottom: 6, width: "100%" },
  teleprompterExitBtn: { backgroundColor: "#1E293B", paddingVertical: 4, paddingHorizontal: 8, borderRadius: 5 },
  teleprompterScrollContent: { paddingBottom: 30, alignItems: "center", width: "100%" },
  teleprompterCard: { width: "100%", maxWidth: 800, backgroundColor: "#1C2541", padding: 14, borderRadius: 16, marginBottom: 12, borderWidth: 1, borderColor: "#3A506B" },
  teleprompterHeaderRow: { flexDirection: "row", justifyContent: "space-between", alignItems: "center", marginBottom: 6, flexWrap: "wrap", gap: 4 },
  teleprompterSongTitle: { color: "#FFF", fontSize: 16, fontWeight: "bold" },
  teleprompterToneBox: { backgroundColor: "#3B82F6", paddingHorizontal: 8, paddingVertical: 3, borderRadius: 5, alignItems: "center" },
  teleprompterControlsRow: { flexDirection: "row", justifyContent: "space-between", alignItems: "center", borderTopWidth: 1, borderTopColor: "#334155", paddingTop: 6, flexWrap: "wrap", gap: 6 },
  teleprompterActionBtn: { paddingVertical: 4, paddingHorizontal: 8, borderRadius: 5 },
  teleprompterLyricsBox: { width: "100%", maxWidth: 800, backgroundColor: "#0F172A", padding: 10, borderRadius: 8, borderWidth: 1, borderColor: "#1E293B", marginBottom: 10 },
  teleprompterLyricsText: { color: "#F8FAFC", fontSize: 15, lineHeight: 25, textAlign: "left" },
  teleprompterNavRow: { flexDirection: "row", justifyContent: "space-between", width: "100%", maxWidth: 800, gap: 8 },
  teleprompterNavBtn: { flex: 1, padding: 10, borderRadius: 6, alignItems: "center" },
});