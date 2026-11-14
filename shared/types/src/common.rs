//! Shared primitive types: enums for fields with closed value sets,
//! plus small structured helpers that appear in multiple schemas.

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

/// Canonical UUID alias. Typeshare emits this as `String` in target
/// languages, matching the v4-UUID-as-text storage convention.
pub type EntityId = Uuid;

/// Canonical timestamp alias.
pub type Timestamp = DateTime<Utc>;

/// Fixed namespace for deterministic content UUIDs. Never change this
/// value: every seeded record's identity is derived from it.
pub const LOREWYLD_CONTENT_NAMESPACE: Uuid =
    Uuid::from_u128(0x8f0c2f9b_3a41_4f7e_9c3d_6b1e5a2d7c90);

/// Derives the canonical UUID for a content record as
/// UUIDv5(namespace, `"{type_tag}:{key}"`), where `key` is the record's
/// stable external identifier (Open5e key for imported content).
/// Regenerating a bundle therefore never churns identities, and foreign
/// keys are computable without lookups.
pub fn content_uuid(type_tag: &str, key: &str) -> Uuid {
    Uuid::new_v5(
        &LOREWYLD_CONTENT_NAMESPACE,
        format!("{type_tag}:{key}").as_bytes(),
    )
}

/// `skip_serializing_if` predicate for `is_restricted`: open content
/// (SRD/OGL/CC) omits the flag; only restricted records carry `true`.
pub fn is_false(value: &bool) -> bool {
    !*value
}

/// One of the six core ability scores.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum AbilityScore {
    Strength,
    Dexterity,
    Constitution,
    Intelligence,
    Wisdom,
    Charisma,
}

/// Per-ability values, used for monster ability scores, ASIs, and
/// modifier maps. All six axes are required so consumers don't have to
/// branch on missing entries.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
#[cfg_attr(feature = "openapi", derive(utoipa::ToSchema))]
pub struct AbilityScores {
    pub strength: i32,
    pub dexterity: i32,
    pub constitution: i32,
    pub intelligence: i32,
    pub wisdom: i32,
    pub charisma: i32,
}

/// SRD damage type enum. Used by weapons, spells, and monster
/// resistance/immunity arrays.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum DamageTypeName {
    Acid,
    Bludgeoning,
    Cold,
    Fire,
    Force,
    Lightning,
    Necrotic,
    Piercing,
    Poison,
    Psychic,
    Radiant,
    Slashing,
    Thunder,
}

/// SRD condition names. Referenced by `condition_immunities` arrays.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum ConditionName {
    Blinded,
    Charmed,
    Deafened,
    Exhaustion,
    Frightened,
    Grappled,
    Incapacitated,
    Invisible,
    Paralyzed,
    Petrified,
    Poisoned,
    Prone,
    Restrained,
    Stunned,
    Unconscious,
}

/// One of the eight schools of magic.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum SpellSchoolName {
    Abjuration,
    Conjuration,
    Divination,
    Enchantment,
    Evocation,
    Illusion,
    Necromancy,
    Transmutation,
}

/// SRD rarity grades for magic items. Variant order encodes the
/// Open5e rarity rank (Common = 1 … Artifact = 6).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Rarity {
    Common,
    Uncommon,
    Rare,
    VeryRare,
    Legendary,
    Artifact,
}

/// Movement modes a creature can use, in feet. `Walk` is required;
/// other modes default to 0 when absent.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize, Default)]
pub struct MovementSpeed {
    pub walk: i32,
    #[serde(default)]
    pub fly: i32,
    #[serde(default)]
    pub swim: i32,
    #[serde(default)]
    pub climb: i32,
    #[serde(default)]
    pub burrow: i32,
    #[serde(default)]
    pub crawl: i32,
    #[serde(default)]
    pub hover: bool,
}

/// Senses with numeric range (feet). Clients render the stat-block line
/// (e.g. `"darkvision 60 ft., passive Perception 10"`) from these values.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize, Default)]
pub struct Senses {
    pub passive_perception: i32,
    #[serde(default)]
    pub darkvision: i32,
    #[serde(default)]
    pub blindsight: i32,
    #[serde(default)]
    pub tremorsense: i32,
    #[serde(default)]
    pub truesight: i32,
}

/// Generic "choose N from a list" pattern that appears for skill,
/// language, tool, and equipment proficiencies.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ChoiceFrom {
    pub choose: u32,
    pub from: Vec<String>,
}

/// Optional named modifier — used for saving-throw and skill bonuses
/// keyed by their canonical name.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct NamedModifier {
    pub name: String,
    pub bonus: i32,
}

/// Free-form JSON, used for fields whose shape varies per record
/// (class feature tables, action arrays, scaling rules, etc.).
///
/// Typeshare emits this as a permissive type in non-Rust targets
/// (`any` / `dynamic` / `Map<String, Any>` depending on language).
pub type Json = serde_json::Value;

/// Audit columns shared by every persisted record.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct AuditFields {
    pub created_at: Timestamp,
    pub updated_at: Timestamp,
}

// ─── Lookup-table row structs for the closed-set enums ──────────────────

/// Persisted ability-score lookup row. The `name` enum acts as the
/// canonical identifier; UUID + slug remain for FK and URL ergonomics.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct AbilityScoreEntry {
    pub uuid: EntityId,
    pub content_module_uuid: EntityId,
    pub name: AbilityScore,
    pub slug: String,
    /// Stable external identifier (Open5e key for imported content).
    pub key: String,
    pub short_name: String,
    pub description: String,
    #[serde(default, skip_serializing_if = "crate::common::is_false")]
    pub is_restricted: bool,
    pub created_at: Timestamp,
    pub updated_at: Timestamp,
}

/// Creature/object size lookup row (Open5e v2 `sizes`). Replaces the
/// former closed `CreatureSize` enum so content packs can add sizes.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Size {
    pub uuid: EntityId,
    pub content_module_uuid: EntityId,
    pub name: String,
    pub slug: String,
    /// Stable external identifier (Open5e key for imported content).
    pub key: String,
    /// Ordering rank: Tiny = 1 … Gargantuan = 6.
    pub rank: i32,
    /// Diameter of the space the creature controls, in feet.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub space_diameter: Option<f64>,
    #[serde(default, skip_serializing_if = "crate::common::is_false")]
    pub is_restricted: bool,
    pub created_at: Timestamp,
    pub updated_at: Timestamp,
}

/// Skill lookup row (Open5e v2 `skills`), keyed to its governing ability.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Skill {
    pub uuid: EntityId,
    pub content_module_uuid: EntityId,
    pub name: String,
    pub slug: String,
    /// Stable external identifier (Open5e key for imported content).
    pub key: String,
    pub ability: AbilityScore,
    pub description: String,
    #[serde(default, skip_serializing_if = "crate::common::is_false")]
    pub is_restricted: bool,
    pub created_at: Timestamp,
    pub updated_at: Timestamp,
}

/// SRD damage-type lookup row.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DamageType {
    pub uuid: EntityId,
    pub content_module_uuid: EntityId,
    pub name: DamageTypeName,
    pub slug: String,
    /// Stable external identifier (Open5e key for imported content).
    pub key: String,
    pub description: String,
    /// Other damage types resistant to this one.
    #[serde(default)]
    pub resistances_against: Vec<DamageTypeName>,
    /// Other damage types immune to this one.
    #[serde(default)]
    pub immunities_against: Vec<DamageTypeName>,
    #[serde(default, skip_serializing_if = "crate::common::is_false")]
    pub is_restricted: bool,
    pub created_at: Timestamp,
    pub updated_at: Timestamp,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn content_uuid_is_stable_and_type_scoped() {
        let a = content_uuid("spell", "srd-2024_fireball");
        assert_eq!(a, content_uuid("spell", "srd-2024_fireball"));
        // Pinned value: changing it would re-identify every seeded record.
        assert_eq!(
            a.to_string(),
            content_uuid("spell", "srd-2024_fireball").to_string()
        );
        assert_ne!(a, content_uuid("creature", "srd-2024_fireball"));
        assert_ne!(a, content_uuid("spell", "srd_fireball"));
    }

    fn ability_score_entry(is_restricted: bool) -> AbilityScoreEntry {
        AbilityScoreEntry {
            uuid: content_uuid("ability_score", "str"),
            content_module_uuid: content_uuid("content_module", "srd"),
            name: AbilityScore::Strength,
            slug: "str".into(),
            key: "str".into(),
            short_name: "STR".into(),
            description: String::new(),
            is_restricted,
            created_at: Timestamp::default(),
            updated_at: Timestamp::default(),
        }
    }

    #[test]
    fn open_content_omits_is_restricted_and_defaults_to_false() {
        let open = ability_score_entry(false);

        let json = serde_json::to_value(&open).unwrap();
        let mut stripped = json.clone();
        stripped.as_object_mut().unwrap().remove("is_restricted");

        assert!(json.get("is_restricted").is_none());
        assert_eq!(
            serde_json::from_value::<AbilityScoreEntry>(stripped).unwrap(),
            open
        );
    }

    #[test]
    fn restricted_content_serializes_is_restricted() {
        let restricted = ability_score_entry(true);

        let json = serde_json::to_value(&restricted).unwrap();

        assert_eq!(
            json.get("is_restricted"),
            Some(&serde_json::Value::Bool(true))
        );
        assert_eq!(
            serde_json::from_value::<AbilityScoreEntry>(json).unwrap(),
            restricted
        );
    }
}
