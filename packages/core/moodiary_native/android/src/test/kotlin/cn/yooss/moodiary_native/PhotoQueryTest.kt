package cn.yooss.moodiary_native

import org.junit.Assert.assertEquals
import org.junit.Test

class PhotoQueryTest {
    @Test fun displayDimensionsFollowRotation() {
        assertEquals(3L to 4L, photoDimensions(4, 3, 90))
        assertEquals(3L to 4L, photoDimensions(4, 3, 270))
        assertEquals(4L to 3L, photoDimensions(4, 3, 180))
    }

    @Test fun thumbnailsFitWithoutUpscalingOrVanishing() {
        assertEquals(96 to 128, photoSize(3000, 4000, 128))
        assertEquals(32 to 16, photoSize(32, 16, 128))
        assertEquals(128 to 1, photoSize(5000, 1, 128))
    }
}
