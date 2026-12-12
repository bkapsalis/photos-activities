import {
  DocumentData,
  DocumentSnapshot,
  FieldValue,
  getFirestore,
  Timestamp,
  Transaction,
} from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";

import { Animal, animalCommentText, isFlagged, SafetyVerdict } from "./analysis";
import { AI_AUTHOR, MAX_INLINE_IMAGE_BYTES } from "./config";
import { Analyzer, ImageData, Usage } from "./model";

/**
 * What photoAnalysis/{photoId} holds: the AI's look at a photo, kept apart
 * from the photo itself because only moderators may read the safety verdict
 * (see firestore.rules).
 */
export interface StoredAnalysis {
  status: "done" | "failed";
  model: string;
  analyzedAt: Timestamp;
  safety?: SafetyVerdict;
  flagged?: boolean;
  animals?: Animal[];
  usage?: Usage;
  /** Why it failed, for status "failed". */
  error?: string;
  /**
   * The AI comments last posted (even none). A moderator may have deleted
   * some since; the ids are checked before anything is posted again.
   */
  animalComments?: {
    postedAt: Timestamp;
    count: number;
    commentIds: string[];
  };
  /**
   * When someone other than a moderator had the model look again, which
   * each photo allows once (see postAnimalComments).
   */
  secondLookAt?: Timestamp;
}

/** What happened when someone asked for a photo's animals. */
export interface AnimalCommentsOutcome {
  status: "posted" | "noAnimals" | "alreadyPosted";
  count: number;
  names: string[];
}

/** A photo that is gone, or a URL the server cannot read the image from. */
export class PhotoProblem extends Error {
  constructor(
    message: string,
    readonly kind: "notFound" | "unreadable" | "tooLarge",
  ) {
    super(message);
  }
}

const db = () => getFirestore();
const photoRef = (photoId: string) => db().collection("photos").doc(photoId);
export const analysisRef = (photoId: string) =>
  db().collection("photoAnalysis").doc(photoId);
const commentsRef = (photoId: string) =>
  db().collection("comments").doc(photoId).collection("messages");

/**
 * The bucket and object path inside a Firebase Storage download URL, which
 * is what PhotoPost.imageUrl holds:
 * https://firebasestorage.googleapis.com/v0/b/BUCKET/o/ENCODED_PATH?alt=media&token=...
 * Null for anything else.
 */
export function storageLocation(
  imageUrl: string,
): { bucket: string; path: string } | null {
  let url: URL;
  try {
    url = new URL(imageUrl);
  } catch {
    return null;
  }
  if (url.hostname !== "firebasestorage.googleapis.com") return null;
  const match = /^\/v0\/b\/([^/]+)\/o\/(.+)$/.exec(url.pathname);
  if (!match) return null;
  try {
    return { bucket: match[1], path: decodeURIComponent(match[2]) };
  } catch {
    return null;
  }
}

/** Reads a photo's image file straight from Storage. */
async function loadImage(imageUrl: string): Promise<ImageData> {
  const location = storageLocation(imageUrl);
  if (!location) {
    throw new PhotoProblem("The image is not in Firebase Storage.", "unreadable");
  }
  const file = getStorage().bucket(location.bucket).file(location.path);
  const [metadata] = await file.getMetadata();
  if (Number(metadata.size ?? 0) > MAX_INLINE_IMAGE_BYTES) {
    throw new PhotoProblem("The image is too large to send.", "tooLarge");
  }
  const [bytes] = await file.download();
  return { bytes, mimeType: metadata.contentType ?? "image/jpeg" };
}

/**
 * Has the model look at a photo and saves what it found. A failure is saved
 * too, so it can be seen and retried, and is then thrown.
 */
export async function analyzePhoto(
  photoId: string,
  photo: DocumentData,
  analyze: Analyzer,
): Promise<StoredAnalysis> {
  let stored: StoredAnalysis;
  try {
    const image = await loadImage(String(photo.imageUrl ?? ""));
    const { analysis, model, usage } = await analyze(image, {
      locationName: photo.locationName,
      locationRegion: photo.locationRegion,
      category: photo.category,
    });
    stored = {
      status: "done",
      model,
      analyzedAt: Timestamp.now(),
      safety: analysis.safety,
      flagged: isFlagged(analysis.safety),
      animals: analysis.animals,
      usage,
    };
  } catch (error) {
    // Merged, like a success below, so a record of comments already posted
    // is never lost.
    await analysisRef(photoId).set(
      {
        status: "failed",
        model: "",
        analyzedAt: Timestamp.now(),
        error: error instanceof Error ? error.message : String(error),
      } satisfies StoredAnalysis,
      { merge: true },
    );
    throw error;
  }
  // A re-check replaces the findings but keeps any record of comments
  // already posted, so they are never posted twice.
  await analysisRef(photoId).set(
    { ...stored, error: FieldValue.delete() },
    { merge: true },
  );
  return stored;
}

/**
 * Posts one AI comment per animal in the photo, looking at it first if that
 * has not happened yet.
 *
 * Asked again while all its comments are still there, it says so and costs
 * nothing. Once a moderator has deleted any of them, or if it found no
 * animals, the model looks afresh and the animals no remaining AI comment
 * covers are posted: that is how a deleted comment is regenerated. Two
 * requests at once post only once.
 *
 * A moderator ([byModerator]) gets that fresh look every time. Anyone else
 * gets what the look when the photo was posted found, and one fresh look
 * per photo when that would show them no animal at all: the first look
 * missed it, or a moderator deleted its comment and nobody had it written
 * again. Either way the app would tell them there are no animals, which a
 * tester saw on a clear heron. So however often anyone asks, a photo costs
 * at most one look more.
 */
export async function postAnimalComments(
  photoId: string,
  analyze: Analyzer,
  byModerator = true,
): Promise<AnimalCommentsOutcome> {
  const photo = await photoRef(photoId).get();
  if (!photo.exists) {
    throw new PhotoProblem("That photo no longer exists.", "notFound");
  }
  const existing = (await analysisRef(photoId).get()).data() as
    | StoredAnalysis
    | undefined;
  const earlier = existing?.animalComments;
  if (earlier) {
    const ids = earlier.commentIds;
    const kept = await keptComments(photoId, ids);
    if (ids.length > 0 && kept.length === ids.length) {
      return alreadyPosted(existing);
    }
    if (
      !byModerator &&
      (kept.length > 0 || !(await claimSecondLook(photoId)))
    ) {
      return {
        status: "alreadyPosted",
        count: kept.length,
        names: kept.flatMap((snap) => snap.get("animal.commonName") ?? []),
      };
    }
    // A fresh look, not the answer behind the comments that were deleted.
    await analyzePhoto(photoId, photo.data()!, analyze);
  } else if (
    !byModerator &&
    existing?.status === "done" &&
    (existing.animals ?? []).length === 0
  ) {
    // The look when it was posted found no animals, and someone is asking
    // about them, so it may have missed one. (A moderator asking again
    // gets a fresh look above; the batch keeps the look it has.)
    if (await claimSecondLook(photoId)) {
      await analyzePhoto(photoId, photo.data()!, analyze);
    }
  } else if (existing?.status !== "done") {
    // A failed look is retried by a moderator, so a photo the model keeps
    // failing on cannot run up a bill.
    if (existing && !byModerator) {
      throw new PhotoProblem(
        "The AI could not look at this photo.",
        "unreadable",
      );
    }
    await analyzePhoto(photoId, photo.data()!, analyze);
  }

  return db().runTransaction(async (tx) => {
    const [analysisSnap, photoSnap] = await Promise.all([
      tx.get(analysisRef(photoId)),
      tx.get(photoRef(photoId)),
    ]);
    if (!photoSnap.exists) {
      throw new PhotoProblem("That photo no longer exists.", "notFound");
    }
    const analysis = analysisSnap.data() as StoredAnalysis;
    // Another request posted while this one was looking.
    if (!samePosting(analysis.animalComments, earlier)) {
      return alreadyPosted(analysis);
    }

    const kept = await keptComments(photoId, earlier?.commentIds ?? [], tx);
    const covered = new Set(
      kept.flatMap((snap) => namesOf(snap.get("animal"))),
    );
    const animals = (analysis.animals ?? []).filter(
      (animal) => !namesOf(animal).some((name) => covered.has(name)),
    );
    const commentIds = kept.map((snap) => snap.id);
    for (const animal of animals) {
      const comment = commentsRef(photoId).doc();
      commentIds.push(comment.id);
      tx.create(comment, {
        ...AI_AUTHOR,
        text: animalCommentText(animal),
        timestamp: FieldValue.serverTimestamp(),
        heartCount: 0,
        // What the app reads to badge the comment and lay it out. People
        // cannot write either field: firestore.rules list what a comment
        // may hold.
        ai: true,
        animal,
      });
    }
    if (animals.length > 0) {
      // As the app does for a person's comment: the count on the photo
      // moves in the same write as the thread.
      tx.update(photoRef(photoId), {
        commentCount: FieldValue.increment(animals.length),
      });
    }
    tx.update(analysisRef(photoId), {
      animalComments: {
        postedAt: FieldValue.serverTimestamp(),
        count: commentIds.length,
        commentIds,
      },
    });
    if (animals.length > 0) {
      return {
        status: "posted",
        count: animals.length,
        names: animals.map((animal) => animal.commonName),
      };
    }
    // The fresh look found only animals whose comments are still there.
    return {
      status: kept.length > 0 ? "alreadyPosted" : "noAnimals",
      count: kept.length,
      names: kept.flatMap((snap) => snap.get("animal.commonName") ?? []),
    };
  });
}

/**
 * Whether someone other than a moderator may have the model look at the
 * photo again: true the first time only. Two requests at once still get
 * one look between them.
 */
async function claimSecondLook(photoId: string): Promise<boolean> {
  return db().runTransaction(async (tx) => {
    const snap = await tx.get(analysisRef(photoId));
    if (snap.get("secondLookAt")) return false;
    tx.set(
      analysisRef(photoId),
      { secondLookAt: FieldValue.serverTimestamp() },
      { merge: true },
    );
    return true;
  });
}

/** Those of the photo's comments [ids] that nobody has deleted. */
async function keptComments(
  photoId: string,
  ids: string[],
  tx?: Transaction,
): Promise<DocumentSnapshot[]> {
  if (ids.length === 0) return [];
  const refs = ids.map((id) => commentsRef(photoId).doc(id));
  const snaps = await (tx ? tx.getAll(...refs) : db().getAll(...refs));
  return snaps.filter((snap) => snap.exists);
}

/** Whether [now] is still the posting this request saw at its start. */
function samePosting(
  now: StoredAnalysis["animalComments"],
  seen: StoredAnalysis["animalComments"],
): boolean {
  if (!now || !seen) return !now && !seen;
  return now.postedAt.isEqual(seen.postedAt);
}

/**
 * The names an animal goes by, either of which marks it as one a kept
 * comment already covers: a fresh look may word the other differently.
 */
function namesOf(animal: Partial<Animal> | undefined): string[] {
  return [animal?.scientificName, animal?.commonName]
    .filter((name): name is string => typeof name === "string" && name !== "")
    .map((name) => name.toLowerCase());
}

function alreadyPosted(analysis: StoredAnalysis): AnimalCommentsOutcome {
  return {
    status: "alreadyPosted",
    count: analysis.animalComments?.count ?? 0,
    names: (analysis.animals ?? []).map((animal) => animal.commonName),
  };
}

export interface BatchOutcome {
  /** Photos handled in this call. */
  checked: number;
  commentsAdded: number;
  /** Photos in this call that could not be checked. */
  failed: number;
  /** Photos still waiting after this call. */
  remaining: number;
  /**
   * Photos whose check has failed, this call's included. Batches leave them
   * out; the per-photo button retries them.
   */
  failedTotal: number;
}

/**
 * Posts the animals for the next [limit] photos that have not had theirs
 * posted. The app calls it again until nothing remains, showing progress,
 * so no single call runs into the function's time limit.
 *
 * Photos whose check failed before are left out, so one bad image cannot
 * stall the run; the per-photo button retries them.
 */
export async function postAnimalCommentsBatch(
  limit: number,
  analyze: Analyzer,
): Promise<BatchOutcome> {
  const photos = await db().collection("photos").select().get();
  if (photos.empty) {
    return {
      checked: 0,
      commentsAdded: 0,
      failed: 0,
      remaining: 0,
      failedTotal: 0,
    };
  }
  const analyses = await db().getAll(
    ...photos.docs.map((doc) => analysisRef(doc.id)),
    { fieldMask: ["status", "animalComments"] },
  );

  const waiting: string[] = [];
  let failedEarlier = 0;
  analyses.forEach((snap, i) => {
    const analysis = snap.data() as StoredAnalysis | undefined;
    if (analysis?.animalComments) return;
    if (analysis?.status === "failed") {
      failedEarlier++;
      return;
    }
    waiting.push(photos.docs[i].id);
  });

  const batch = waiting.slice(0, limit);
  let commentsAdded = 0;
  let failed = 0;
  await inParallel(batch, 4, async (photoId) => {
    try {
      const outcome = await postAnimalComments(photoId, analyze);
      if (outcome.status === "posted") commentsAdded += outcome.count;
    } catch {
      // analyzePhoto saved the failure, which keeps it out of later batches.
      failed++;
    }
  });

  return {
    checked: batch.length,
    commentsAdded,
    failed,
    remaining: waiting.length - batch.length,
    failedTotal: failedEarlier + failed,
  };
}

/** Runs [work] over [items], at most [width] at a time. */
async function inParallel<T>(
  items: T[],
  width: number,
  work: (item: T) => Promise<void>,
): Promise<void> {
  let next = 0;
  const lanes = Array.from({ length: Math.min(width, items.length) }, async () => {
    while (next < items.length) await work(items[next++]);
  });
  await Promise.all(lanes);
}
