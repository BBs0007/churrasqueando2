import { forwardRef, useEffect, useImperativeHandle, useRef } from "react";

type VdoMediaEvent = "ended" | "loadedmetadata" | "pause" | "play";

type VdoVideoElement = {
  currentTime: number;
  duration: number;
  paused: boolean;
  ended: boolean;
  playbackRate: number;
  play: () => Promise<void>;
  pause: () => Promise<void>;
  addEventListener: (type: VdoMediaEvent, listener: () => void) => void;
  removeEventListener: (type: VdoMediaEvent, listener: () => void) => void;
};

type VdoPlayerInstance = { video: VdoVideoElement };

declare global {
  interface Window {
    VdoPlayer?: {
      getInstance: (iframe: HTMLIFrameElement) => VdoPlayerInstance;
    };
  }
}

export type VdoCipherVideoControls = {
  currentTime: number;
  duration: number;
  paused: boolean;
  ended: boolean;
  playbackRate: number;
  play: () => Promise<void>;
  pause: () => Promise<void>;
};

type VdoCipherPlayerProps = {
  src: string;
  playbackRate: number;
  onReady: () => void;
  onLoadedMetadata: () => void;
  onPlay: () => void;
  onPause: () => void;
  onEnded: () => void;
  onError: (message: string) => void;
};

let apiPromise: Promise<void> | null = null;

function loadVdoPlayerApi() {
  if (window.VdoPlayer) return Promise.resolve();
  if (apiPromise) return apiPromise;

  apiPromise = new Promise<void>((resolve, reject) => {
    const existingScript = document.querySelector<HTMLScriptElement>(
      'script[data-vdocipher-player-api="true"]',
    );
    if (existingScript?.dataset["loaded"] === "true") {
      reject(new Error("No se pudo inicializar la API del reproductor de VdoCipher."));
      return;
    }

    const script = existingScript ?? document.createElement("script");
    const handleLoad = () => {
      script.dataset["loaded"] = "true";
      if (window.VdoPlayer) resolve();
      else {
        script.remove();
        reject(new Error("VdoCipher no cargó su API de reproducción."));
      }
    };
    const handleError = () => {
      script.remove();
      reject(new Error("No se pudo cargar la API de VdoCipher."));
    };

    script.addEventListener("load", handleLoad, { once: true });
    script.addEventListener("error", handleError, { once: true });
    if (!existingScript) {
      script.dataset["vdocipherPlayerApi"] = "true";
      script.src = "https://player.vdocipher.com/v2/api.js";
      document.head.appendChild(script);
    }
  }).catch((error: unknown) => {
    apiPromise = null;
    throw error;
  });

  return apiPromise;
}

export const VdoCipherPlayer = forwardRef<VdoCipherVideoControls, VdoCipherPlayerProps>(
  function VdoCipherPlayer(
    { src, playbackRate, onReady, onLoadedMetadata, onPlay, onPause, onEnded, onError },
    forwardedRef,
  ) {
    const iframeRef = useRef<HTMLIFrameElement>(null);
    const playerRef = useRef<VdoPlayerInstance | null>(null);
    const playbackRateRef = useRef(playbackRate);
    const handlersRef = useRef({
      onReady,
      onLoadedMetadata,
      onPlay,
      onPause,
      onEnded,
      onError,
    });
    playbackRateRef.current = playbackRate;
    handlersRef.current = { onReady, onLoadedMetadata, onPlay, onPause, onEnded, onError };

    useImperativeHandle(
      forwardedRef,
      () => ({
        get currentTime() {
          return playerRef.current?.video.currentTime ?? 0;
        },
        get duration() {
          return playerRef.current?.video.duration ?? 0;
        },
        get paused() {
          return playerRef.current?.video.paused ?? true;
        },
        get ended() {
          return playerRef.current?.video.ended ?? false;
        },
        get playbackRate() {
          return playerRef.current?.video.playbackRate ?? playbackRateRef.current;
        },
        set playbackRate(rate: number) {
          if (playerRef.current) playerRef.current.video.playbackRate = rate;
        },
        play() {
          const video = playerRef.current?.video;
          if (!video)
            return Promise.reject(new Error("El reproductor de VdoCipher no está listo."));
          return video.play();
        },
        pause() {
          const video = playerRef.current?.video;
          return video ? video.pause() : Promise.resolve();
        },
      }),
      [],
    );

    useEffect(() => {
      let cancelled = false;
      let iframeLoaded = false;
      let boundPlayer: VdoPlayerInstance | null = null;
      const registeredListeners: Array<[VdoMediaEvent, () => void]> = [];
      const iframe = iframeRef.current;

      const bindPlayer = () => {
        if (cancelled || !iframeLoaded || !iframe || !window.VdoPlayer || boundPlayer) return;
        try {
          boundPlayer = window.VdoPlayer.getInstance(iframe);
          playerRef.current = boundPlayer;
          boundPlayer.video.playbackRate = playbackRateRef.current;

          const listeners: Array<[VdoMediaEvent, () => void]> = [
            ["loadedmetadata", () => handlersRef.current.onLoadedMetadata()],
            ["play", () => handlersRef.current.onPlay()],
            ["pause", () => handlersRef.current.onPause()],
            ["ended", () => handlersRef.current.onEnded()],
          ];
          for (const [event, listener] of listeners) {
            boundPlayer.video.addEventListener(event, listener);
            registeredListeners.push([event, listener]);
          }
          handlersRef.current.onReady();
        } catch (error: unknown) {
          handlersRef.current.onError(
            error instanceof Error ? error.message : "No se pudo inicializar el reproductor.",
          );
        }
      };

      const handleIframeLoad = () => {
        iframeLoaded = true;
        bindPlayer();
      };

      iframe?.addEventListener("load", handleIframeLoad);
      void loadVdoPlayerApi()
        .then(bindPlayer)
        .catch((error: unknown) => {
          if (!cancelled) {
            handlersRef.current.onError(
              error instanceof Error ? error.message : "No se pudo cargar el reproductor.",
            );
          }
        });

      return () => {
        cancelled = true;
        iframe?.removeEventListener("load", handleIframeLoad);
        if (boundPlayer) {
          for (const [event, listener] of registeredListeners) {
            boundPlayer.video.removeEventListener(event, listener);
          }
        }
        if (playerRef.current === boundPlayer) playerRef.current = null;
      };
    }, [src]);

    useEffect(() => {
      if (playerRef.current) playerRef.current.video.playbackRate = playbackRate;
    }, [playbackRate]);

    return (
      <iframe
        ref={iframeRef}
        src={src}
        title="Video del curso"
        allow="encrypted-media"
        allowFullScreen
        className="h-full w-full border-0"
      />
    );
  },
);
