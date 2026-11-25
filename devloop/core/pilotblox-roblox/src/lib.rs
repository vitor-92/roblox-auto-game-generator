//! The Roblox side of the PilotBlox core. The creator's Open Cloud key lives
//! only in the system vault on their machine ([`vault`]); it never goes to
//! our server, to a file or to a log.

pub mod ads;
pub mod http;
pub mod keycheck;
pub mod kit;
pub mod luau;
pub mod page;
pub mod passes;
pub mod products;
pub mod publish;
pub mod questionnaire;
pub mod session;
pub mod vault;

pub use ads::{AdsConfirmation, AdsError, Campaign, CampaignDraft};
pub use http::{Transport, UreqTransport};
pub use keycheck::{Action, KeyReport, Problem, check_key};
pub use kit::{CreatorHub, KitItem, PageText, QuestionAnswer, build_kit, questionnaire_from_files};
pub use luau::{CloudRun, LogLine, LuauError, run_cloud_test};
pub use page::{PageConfirmation, PageError, PageImages, Polling, Thumbnail, set_page_images};
pub use passes::{ExistingPass, PassPlan, PassSpec, apply_passes, plan_passes, validate_passes};
pub use products::{
    ProductError, ProductPlan, ProductSpec, ProductsConfirmation, apply_plan, plan_products,
    validate_catalog,
};
pub use publish::{
    LiveConfirmation, PlaceTarget, PublishError, PublishMode, Published, publish_place,
};
pub use session::{
    NewExperience, PageTextSent, RobloxAccount, RobloxSession, SessionError, UreqWebTransport, Web,
    WebConfirmation, WebTransport,
};
pub use session::{allow_studio_api_access, set_server_size};
pub use vault::{MemoryStore, OpenCloudKey, SecretStore, SystemStore, Vault, VaultError};
