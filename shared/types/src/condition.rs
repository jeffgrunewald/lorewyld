use serde::{Deserialize, Serialize};

use crate::common::{ConditionName, EntityId, Timestamp};

/// A standard SRD condition with mechanical effects on creatures.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Condition {
    pub uuid: EntityId,
    pub content_module_uuid: EntityId,
    pub name: ConditionName,
    pub slug: String,
    /// Stable external identifier (Open5e key for imported content).
    pub key: String,
    /// Description matching the module's game edition (Open5e v2 ships
    /// multi-edition descriptions; the generator selects one).
    pub desc: String,
    #[serde(default, skip_serializing_if = "crate::common::is_false")]
    pub is_restricted: bool,
    pub created_at: Timestamp,
    pub updated_at: Timestamp,
}
