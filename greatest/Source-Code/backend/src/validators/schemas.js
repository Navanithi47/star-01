import { z } from 'zod';

export const deviceIdSchema = z.string().trim().min(3).max(128);

export const metadataItemSchema = z
  .object({
    mediaId: z.string().trim().min(1).max(128),
    displayName: z.string().trim().min(1).max(255),
    mediaType: z.enum(['image', 'video']),
    sizeBytes: z.number().int().nonnegative(),
    checksum: z.string().trim().max(128).optional().nullable(),
    capturedAt: z.string().datetime(),
  })
  .strict();

export const upsertMetadataBodySchema = z.object({
  deviceId: deviceIdSchema,
  items: z.array(metadataItemSchema).min(1).max(500),
});

export const listMetadataQuerySchema = z.object({
  deviceId: deviceIdSchema,
  limit: z.coerce.number().int().min(1).max(500).default(100),
});

export const syncRecordSchema = z
  .object({
    id: z.string().trim().min(1).max(128),
    title: z.string().trim().min(1).max(255),
    operationType: z.string().trim().min(1).max(64),
    originalBytes: z.number().int().nonnegative(),
    processedBytes: z.number().int().nonnegative(),
    isRecoverable: z.boolean().default(false),
    isRecovered: z.boolean().default(false),
    createdAt: z.string().datetime(),
    updatedAt: z.string().datetime().optional(),
  })
  .strict();

export const pushSyncBodySchema = z.object({
  deviceId: deviceIdSchema,
  records: z.array(syncRecordSchema).min(1).max(500),
});

export const pullSyncQuerySchema = z.object({
  deviceId: deviceIdSchema,
  since: z.string().datetime().optional(),
});
