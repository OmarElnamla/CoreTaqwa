// Reads public playlists and videos with the YouTube Data API. Nothing that
// YouTube returns is saved.

import { PlanError } from "./problem.ts";

export const maxVideos = 50;

/** A public video, as YouTube describes it. */
export interface Video {
  id: string;
  title: string;
  description: string;
  /** Only to estimate the time of a course. Never saved, never sent on. */
  seconds: number;
}

/** "PT1H2M3S" in seconds. 0 for a live video, which has no length yet. */
export function secondsFrom(duration: string): number {
  const parts = /^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$/
    .exec(duration)?.slice(1).map((part) => Number(part ?? 0));
  if (!parts) return 0;
  const [days, hours, minutes, seconds] = parts;
  return ((days * 24 + hours) * 60 + minutes) * 60 + seconds;
}

export interface YouTubeSettings {
  key: string;
  url: string;
}

interface Page {
  items: {
    id: string;
    snippet?: { title: string; description: string };
    contentDetails?: { videoId?: string; duration?: string };
    status?: { embeddable: boolean; privacyStatus: string };
  }[];
  nextPageToken?: string;
}

/** The videos that can be played in the app, in the order they were given. */
export async function findVideos(
  request: { playlistIds: string[]; videoIds: string[] },
  settings: YouTubeSettings,
): Promise<{ playlistTitles: string[]; videos: Video[]; skipped: number }> {
  const ids = new Set<string>();
  for (const playlist of request.playlistIds) {
    let page: string | undefined;
    do {
      const result = await read(settings, "playlistItems", {
        part: "contentDetails",
        maxResults: "50",
        playlistId: playlist,
        ...(page && { pageToken: page }),
      });
      for (const item of result.items) ids.add(item.contentDetails!.videoId!);
      if (ids.size > maxVideos) throw new PlanError("too_many_videos");
      page = result.nextPageToken;
    } while (page);
  }
  for (const id of request.videoIds) ids.add(id);
  if (ids.size > maxVideos) throw new PlanError("too_many_videos");

  const all = [...ids];
  const batches = [];
  for (let at = 0; at < all.length; at += 50) {
    batches.push(
      read(settings, "videos", {
        part: "snippet,status,contentDetails",
        maxResults: "50",
        id: all.slice(at, at + 50).join(","),
      }),
    );
  }
  const found = new Map(
    (await Promise.all(batches))
      .flatMap((batch) => batch.items)
      // Other apps may not play the rest. Deleted videos are not even listed.
      .filter((item) =>
        item.status!.embeddable && item.status!.privacyStatus !== "private"
      )
      .map((item) => [item.id, {
        ...item.snippet!,
        seconds: secondsFrom(item.contentDetails?.duration ?? ""),
      }]),
  );
  const videos = all.flatMap((id) => {
    const video = found.get(id);
    return video
      ? [{
        id,
        title: video.title,
        description: video.description,
        seconds: video.seconds,
      }]
      : [];
  });
  if (videos.length === 0) throw new PlanError("no_videos");

  const playlists = request.playlistIds.length === 0
    ? []
    : (await read(settings, "playlists", {
      part: "snippet",
      maxResults: "50",
      id: request.playlistIds.join(","),
    })).items;
  return {
    playlistTitles: playlists.map((item) => item.snippet!.title),
    videos,
    skipped: all.length - videos.length,
  };
}

async function read(
  settings: YouTubeSettings,
  resource: string,
  query: Record<string, string>,
): Promise<Page> {
  const response = await fetch(
    `${settings.url}/${resource}?${new URLSearchParams(query)}`,
    {
      // In a header, so that the key is never part of a logged address.
      headers: { "X-Goog-Api-Key": settings.key },
      signal: AbortSignal.timeout(10_000),
    },
  );
  if (response.ok) return await response.json();
  await response.body?.cancel();
  // A playlist that is private or does not exist.
  if (response.status === 404) throw new PlanError("no_videos");
  console.error(`YouTube ${resource}: ${response.status}`);
  throw new PlanError("unavailable");
}
