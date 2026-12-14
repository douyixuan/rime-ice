# Changelog

All notable changes to this project will be documented in this file.

## [0.1.0] - 2026-12-14

### Added
- 接入万象语法模型（`wanxiang-lts-zh-hans.gram`）并配置 `double_pinyin_flypy` 上下文联想与同音词重排，解决「智能/只能」等上下文混淆问题
- 新增独立个人词库 `cn_dicts/my_personal.dict.yaml` 并挂载至 `rime_ice.dict.yaml`，首批补充「卡词」「提示词」「智能体」「上下文」「工作流」等高频缺失词
- 建立小鹤双拼首选回归验证集（隔离环境下原词库 15/20 → 补词后 20/20，单打 `ving` 保留「只能」）
- 配置 `installation.yaml` `sync_dir` 并新增 `scripts/sync_to_hamster.sh`，支持 Mac 鼠须管（Squirrel）与 iPhone 仓输入法（Hamster）通过 iCloud 双向同步词频及配置镜像

### Changed
- 更新 `.gitignore`，忽略大体积语法模型文件 `*.gram`
