# Azure App Configuration Kubernetes Provider

[Image][image] | [Sample][sample]

## 2.6.10 - December 10, 2026

### Enhancements

* Hardened the Helm chart by quoting the `logVerbosity` value in the provider's container arguments, so the value is always rendered as a single argument. [#216](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/216)
* Rebuilt the image with Go 1.26.12, which includes security fixes, and the latest Azure Linux 3.0 base image.

## 2.6.9 - November 19, 2026

### Enhancements

* Rebuilt the image with Go 1.26.11, which includes security fixes, and the latest Azure Linux 3.0 base image. This release has no code changes.

## 2.6.8 - October 23, 2026

### Enhancements

* Upgraded dependent packages. [#205](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/205)

## 2.7.0-preview - September 2, 2026

### Enhancements

* Added support for loading and refreshing enhanced feature flags from Azure App Configuration's dedicated feature flag endpoint. Feature flags continue to be supported alongside enhanced feature flags; when both have the same name, the enhanced feature flag takes precedence. [#190](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/190)

## 2.6.7 - August 29, 2026

### Bug Fixes

* Fixed a regression in version 2.6.6 where the validating admission policy could reject previously working deployments. The policy was reverted to restore the previous behavior. [#193](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/193), [#194](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/194)

## 2.6.6 - August 25, 2026

### Breaking Changes

* Added a validating admission policy on Kubernetes 1.30 or later to prevent unauthorized use of service accounts referenced by `AzureAppConfigurationProvider` resources for workload identity authentication. The policy was enabled by default and could reject previously working deployments; upgrade to version 2.6.7 or set `serviceAccountAuthorization.enabled=false` to restore the previous behavior. [#191](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/191), [#193](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/193)

## 2.6.5 - July 17, 2026

### Bug Fixes

* Fixed a bug where the provider could overwrite an existing ConfigMap or Secret it did not own if the resource had an owner reference with the same name as the `AzureAppConfigurationProvider` resource. Ownership checks now validate the API version, kind, name, and UID. [#188](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/188)

## 2.6.4 - July 1, 2026

### Enhancements

* Upgraded dependent packages. [#186](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/186)

## 2.6.3 - June 18, 2026

### Enhancements

* Upgraded dependent packages. [#183](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/183)

### Bug Fixes

* Fixed a bug where key-values loaded from a snapshot reference always took precedence over other selectors, ignoring selector order. Snapshot references now participate in the selector chain, so a later selector can override values resolved from a referenced snapshot. [#180](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/180)

## 2.6.0 - March 31, 2026

### Enhancements

* Added support for snapshot references. If a configuration setting's value is a snapshot reference, loading it automatically loads all key-values from the referenced snapshot. This enables dynamically switching between snapshots at runtime. [#166](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/166)
* Added support for specifying the Entra ID audience for authentication with Azure App Configuration. [#164](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/164)
* Upgraded dependent packages. [#165](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/165)
* Upgraded Go version to 1.25. [#165](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/165)

## 2.5.3 - Mar 4, 2026

### Enhancements

* Upgraded dependent packages. [#135](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/158)

## 2.5.2 - Feb 5, 2026

### Enhancements

* Upgraded dependent packages. [#135](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/140)

## 2.5.1 - Jan 8, 2026

### Enhancements

* Upgraded dependent packages. [#135](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/137)

## 2.5.0 - Dec 4, 2025

### Enhancements

* Added support for filtering key-values by tags. [#130](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/130)
* Upgraded dependent packages. [#135](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/135)
* Upgraded go version to 1.24. [#128](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/128)

### Bug Fixes

* Fixed a bug where missing the `configuration` section led to nil pointer dereference during configMap refresh. [#132](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/132)

## 2.4.0 - August 21, 2025

### Enhancements

* Added support for parsing JSON values with comments. [#125](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/125)
* Upgraded dependent packages. [#126](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/126)

## 2.3.1 - June 25, 2025

### Enhancements

* Upgraded dependent packages. [#122](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/122)

### Bug Fixes

* Fixed a bug that caused the refreshing doesn't honor the change of sentinel key after controller restart. [#119](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/119)

## 2.3.0 - May 30, 2025

### Enhancements

* Added support for outputting the Secret data in hierarchical format by specifying the new property `spec.secret.target.secretData` if the Secret is consumed as a mounted file. See [here](https://learn.microsoft.com/azure/azure-app-configuration/reference-kubernetes-provider?tabs=default#:~:text=spec.secret.target.secretData) for detail. [#111](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/111)
* Upgraded dependent packages. [#115](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/115)

## 2.2.4 - May 13, 2025

### Enhancements

* Upgraded dependent packages. [#112](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/112)

## 2.2.3 - April 16, 2025

### Breaking changes

* Starting with version 2.2.3, `FeatureFlagId` is no longer injected when feature flag telemetry is enabled.

### Bug Fixes

* Fixed a bug that caused installation to fail when custom annotations were specified for the service account. [#106](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/106)


## 2.2.2 - April 3, 2025

### Enhancements

* Upgraded dependent packages. [#103](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/103)

## 2.2.1 - March 19, 2025

### Enhancements

* Upgraded dependent packages. [#98](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/98)

## 2.2.0 - March 11, 2025

### Enhancements

* Added support for on-demand refresh of ConfigMap and Secret. While you can set up automatic data refresh, there are times when you might want to trigger an on-demand refresh to get the latest data from App Configuration and Key Vault. To do this, you can modify the `metadata.annotations` section. This enhancement makes the refresh process more flexible and better suited to your workflow. [#87](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/87)
* Added support for variant feature flags.
* Added support for injecting additional telemetry metadata to feature flags if telemetry is enabled, including `FeatureFlagId`, `FeatureFlagReference`, and `ETag`. [#94](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/94)
*  Upgraded dependent packages. [#96](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/96)

### Bug Fixes

* Fixed a bug where the order of feature flags might not be retained between refreshes. [#75](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/75)
* Fixed a regression bug in version 2.1.0 that may cause the Kubernetes provider to crash with an `invalid memory address or nil pointer dereference` error when `selectors.snapshotName` is specified. [#93](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/93)


## 2.1.1 - January 8, 2025

### Enhancements

* Upgraded dependent packages. [#86](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/86), [#90](https://github.com/Azure/AppConfiguration-KubernetesProvider/pull/90) 

## 2.1.0 - November 6, 2024

### Enhancements
* Added support for load balancing mode, which enables your workloads to distribute requests to App Configuration across all available replicas. This enhancement improves the scalability of applications that typically experience high request volumes to App Configuration, ensuring they remain within quota limits. Load balancing mode is disabled by default and can be activated by setting `loadBalancingEnabled` to `true`. [#55](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/55)
* Added support for monitoring all selected key-values. The target ConfigMaps and Secrets will be refreshed if any of key-values are updated. Watching the sentinel key for refresh helps ensure data integrity of configuration changes but it's now optional. [#40](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/40)

### Bug Fixes
* Fixed a bug where ConfigMaps and Secrets may be regenerated even if there is no data change. [#75](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/75)
* Fixed a bug where key-values with no label are not loaded if the label filter is specified as empty string. [#76](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/76)

## 2.0.0 - September 11, 2024

### Breaking changes
* Starting with version 2.0.0, a user-provided service account is required for authenticating with Azure App Configuration using workload identity. This change enhances security through namespace isolation. Previously, a Kubernetes provider's service account was used for all namespaces. For updated instructions, see the documentation on [using workload identity](https://learn.microsoft.com/en-us/azure/azure-app-configuration/reference-kubernetes-provider?tabs=default#use-workload-identity). If you need time to migrate when upgrading to version 2.0.0, you can temporarily set `workloadIdentity.globalServiceAccountEnabled=true` during provider installation. Please note that support for using the provider's service account will be deprecated in a future release.

### Enhancements
* Added support for [multi-platform images](https://docs.docker.com/build/building/multi-platform/). The Kubernetes provider supports `linux/amd` and `linux/arm64` platforms. [#892](https://github.com/Azure/AppConfiguration/issues/892)

### Bug Fixes
* Fixed a bug where a feature flag could be repeatedly added to a ConfigMap if included in multiple feature flag selectors or snapshots.

## 2.0.0-preview - May 15, 2024

### Enhancements
* Added support for [multi-platform images](https://docs.docker.com/build/building/multi-platform/). The Kubernetes provider supports `linux/amd` and `linux/arm64` platforms. [#892](https://github.com/Azure/AppConfiguration/issues/892)

## 1.3.1 - April 25, 2024

### Bug Fixes
* Fixed a regression bug in version 1.3.0 where an empty Kubernetes Secret was not created as specified by the `spec.secret.target property` when no Key Vault references were loaded. [#32](https://github.com/Azure/AppConfiguration-KubernetesProvider/issues/32)

## 1.3.0 - April 17, 2024

### Enhancements
* Added support for replica auto-discovery. For App Configuration stores with geo-replication enabled, the Kubernetes provider will now automatically discover replicas and attempt to connect to them when it fails to connect to user-provided endpoint. This capability allows workloads to leverage geo-replication for enhanced resiliency without redeployment. Replica discovery is enabled by default and can be disabled by setting `replicaDiscoveryEnabled` to `false`.
* Added support for storing Key Vault references of TLS certificates to [Kubernetes TLS Secrets](https://kubernetes.io/docs/concepts/configuration/secret/#tls-secrets). [#821](https://github.com/Azure/AppConfiguration/issues/821)
* Added support for downloading snapshot's key-values from Azure App Configuration, which is useful to safely deploy configuration changes.

## 1.2.0 - March 1, 2024

### Enhancements
* Added support for downloading feature flags from Azure App Configuration.
* Added support for setting `nodeSelector`, `affinity` and `tolerations` when using helm to install Azure App Configuration Kubernetes Provider. It's useful for node assignment management. [#858](https://github.com/Azure/AppConfiguration/issues/858)
* Added support for setting `autoscaling` when using helm to install Azure App Configuration Kubernetes Provider. By default, `autoscaling` is disabled. However, if you have multiple `AzureAppConfigurationProvider` resources to produce multiple ConfigMaps/Secrets, you can enable horizontal pod autoscaling by setting `autoscaling.enabled` to `true`.

## 1.1.0 - December 22, 2023

### Enhancements
* Added the `auth.workloadIdentity.managedIdentityClientIdReference` property for workloadIdentity authentication. It enables the retrieval of the client ID of a user-assigned managed identity from a ConfigMap. [#812](https://github.com/Azure/AppConfiguration/issues/812)
* Added support for outputting the ConfigMap data in hierarchical format by specifying the new property `configMapData.separator` if the ConfigMap is consumed as a mounted file. This feature is useful if the configuration file loader used in your application can't load keys without converting them to the hierarchical format. [#834](https://github.com/Azure/AppConfiguration/issues/834)

### Bug Fixes
* Fixed a bug that may cause the Kubernetes provider to crash with an `invalid memory address or nil pointer dereference` error when a key-value pulled from App Configuration has a `null` value. [#848](https://github.com/Azure/AppConfiguration/issues/848)

## 1.0.0 - November 15, 2023

**Release of the stable API version `v1`**.

### Breaking Changes
* Schema update (see [Azure App Configuration Kubernetes Provider reference](https://learn.microsoft.com/en-us/azure/azure-app-configuration/reference-kubernetes-provider?tabs=default) for the complete schema):
    * Renamed `keyValues` to `configuration`.
    * Renamed `keyVaults` to `secret` and moved it to the root, which is at the same level as `configuration`.
    * Renamed `secret.auth.vaults` to `secret.auth.keyVaults`.
* Added the `configuration.refresh.enabled` property for dynamic configuration. It defaults to `false` and must be set to `true` for dynamic configuration refresh.
* Added the `secret.refresh.enabled` property for periodically resolving Key Vault references. It defaults to `false` and must be set to `true` for associated Kubernetes secret update. 

## 1.0.0-preview4 - September 14, 2023

### New Features
* Added support for periodically resolving Key Vault references to fetch latest version secret and update Kubernetes secret accordingly.
* Added support for consuming the generated ConfigMap as a mounted file besides as environment variables. [#775](https://github.com/Azure/AppConfiguration/issues/775)
* Added support for workload identity authentication. [#795](https://github.com/Azure/AppConfiguration/issues/795)

## 1.0.0-preview3 - July 31, 2023

### New Features

* Added support for dynamic configuration so the corresponding ConfigMap and Secret will be automatically updated when data is changed in Azure App Configuration.
* Added support for access key (aka. connection string) based authentication.

### Bug Fixes

* Fixed an issue that happens while multiple selectors are used.
* Fixed an issue that resolved secrets are not saved in the selected order.

## 1.0.0-preview2 - July 07, 2023

### Bug Fixes

* Fixed a race condition issue that happens while resolving Key Vault references.

## 1.0.0-preview - April 07, 2023

### New Features

* Added support for Key Vault references, which allows resolved secrets to be saved to a Kubernetes Secret.

## 1.0.0-alpha - March 8, 2023

Initial Alpha Release of the Azure App Configuration Kubernetes Provider

### New Features

* Authenticate Azure App Configuration with AAD Service Principal and Managed Identity
* Download key-values from App Configuration to Kubernetes ConfigMap
* Key filtering and label filtering
* Trim prefixes of key names

[image]: https://mcr.microsoft.com/product/azure-app-configuration/kubernetes-provider/about
[sample]: https://learn.microsoft.com/azure/azure-app-configuration/quickstart-azure-kubernetes-service
