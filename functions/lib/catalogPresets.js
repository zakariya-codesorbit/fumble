"use strict";
/**
 * Canonical seed catalog for Wait 2 + Playground presets.
 * Used by seedCatalogPresets and as documentation for Firebase Console uploads.
 * Runtime generation resolves live Firestore docs — not this map.
 */
Object.defineProperty(exports, "__esModule", { value: true });
exports.PLAYGROUND_PRESET_SEEDS = exports.WAIT2_PRESET_SEEDS = void 0;
const MEDIA = "https://media.base44.com/images/public/6a789d07ec305ded14034c10";
const FILES = "https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10";
exports.WAIT2_PRESET_SEEDS = [
    {
        id: "defiant-boxer",
        title: "DEFIANT BOXER",
        subtitle: "Lights on, gloves up, one round left.",
        category: "ACTION",
        place: "a smoky boxing ring",
        note: "You take the hit, wipe your brow, and step back in.",
        mediaType: "image",
        sourceImageUrl: `${MEDIA}/b9ac945df_generated_image.png`,
        sortOrder: 1,
    },
    {
        id: "puppy-attack",
        title: "PUPPY ATTACK",
        subtitle: "Buried alive in puppies.",
        category: "COMEDY",
        place: "a sunny park covered in puppies",
        note: "A whole litter of golden retrievers decided you were the best seat in the park.",
        mediaType: "image",
        sourceImageUrl: `${MEDIA}/8a59b52bb_generated_image.png`,
        sortOrder: 2,
    },
    {
        id: "lone-cowboy",
        title: "THE LONE COWBOY",
        subtitle: "Dust, spurs, and a long ride out.",
        category: "ADVENTURE",
        place: "a dusty western town",
        note: "You ride in at sundown with the whole street watching.",
        mediaType: "image",
        sourceImageUrl: `${MEDIA}/5385cb0df_generated_image.png`,
        sortOrder: 3,
    },
    {
        id: "flamengo-dancer",
        title: "FLAMENGO DANCER",
        subtitle: "Feathers, drums, and a whole stadium on its feet.",
        category: "CARNIVAL",
        place: "a packed stadium carnival at night",
        note: "You dance down the middle of the crowd while the drums go wild.",
        mediaType: "image",
        sourceImageUrl: `${FILES}/4038b7070_flamengo-carnival-dancer.png`,
        sortOrder: 4,
    },
];
exports.PLAYGROUND_PRESET_SEEDS = [
    {
        id: "moon_landing",
        title: "MOON LANDING",
        description: "One giant leap for the two of you.",
        place: "the lunar surface",
        note: "One giant leap for the two of you.",
        mediaType: "image",
        sourceImageUrl: `${MEDIA}/5f1484104_generated_image.png`,
        sortOrder: 1,
    },
    {
        id: "rollercoaster",
        title: "ROLLERCOASTER",
        description: "You two take the ride of your lives.",
        place: "a theme-park rollercoaster",
        note: "You two take the ride of your lives.",
        mediaType: "image",
        sourceImageUrl: `${MEDIA}/c54bd8fb3_generated_image.png`,
        sortOrder: 2,
    },
    {
        id: "bank_robbery",
        title: "BANK ROBBERY",
        description: "You and your partner pull off a daring heist and make your getaway.",
        place: "outside a bank during a getaway",
        note: "You and your partner pull off a daring heist and make your getaway.",
        mediaType: "image",
        sourceImageUrl: `${MEDIA}/9abda915e_generated_image.png`,
        sortOrder: 3,
    },
    {
        id: "skydiving",
        title: "SKYDIVING",
        description: "Jump out of a plane together.",
        place: "freefall high above the earth",
        note: "Jump out of a plane together.",
        mediaType: "image",
        sourceImageUrl: `${MEDIA}/185ed8143_generated_image.png`,
        sortOrder: 4,
    },
    {
        id: "dinosaur_attack",
        title: "DINOSAUR ATTACK",
        description: "You're running for your lives!",
        place: "a prehistoric landscape",
        note: "You're running for your lives!",
        mediaType: "image",
        sourceImageUrl: `${MEDIA}/6024428b8945baf319e985064da0c054_generated_image.png`,
        sortOrder: 5,
    },
    {
        id: "emotional_movie",
        title: "EMOTIONAL MOVIE",
        description: "One tearjerker, two boxes of tissues.",
        place: "a movie theater",
        note: "One tearjerker, two boxes of tissues.",
        mediaType: "image",
        sourceImageUrl: `${FILES}/f0673c2eafc3e00457ea3a01e0577178_emotional-movie.png`,
        sortOrder: 6,
    },
    {
        id: "disco_fever",
        title: "DISCO FEVER",
        description: "You two own the dance floor.",
        place: "a disco dance floor",
        note: "You two own the dance floor.",
        mediaType: "image",
        sourceImageUrl: `${FILES}/8562ce4302ca4ed4c37b6538c1148080_disco-fever.png`,
        sortOrder: 7,
    },
    {
        id: "big_wave",
        title: "BIG WAVE",
        description: "You take on a monster wave together.",
        place: "a massive ocean wave",
        note: "You take on a monster wave together.",
        mediaType: "image",
        sourceImageUrl: `${MEDIA}/ad9d10e74_generated_image.png`,
        sortOrder: 8,
    },
];
//# sourceMappingURL=catalogPresets.js.map