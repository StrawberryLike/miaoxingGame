# Tripo AI 3D 建模教程（B 方案用，5 分钟上手）

> 用途：用 AI 生成精致的 Q版猫 3D 模型，替换程序化低多边形打样。做完把模型文件发给我（或放到 miaoxing/assets/models3d/tripo/），我来渲染进游戏。
> 成本：免费额度每天可生成几个模型，足够先做首发三猫。

## 1. 注册（1 分钟）

1. 浏览器打开 https://www.tripo3d.ai
2. 右上角 Sign Up → 用邮箱注册（或用 Google 账号直接登录）
3. 登录后进入首页

## 2. 生成模型（2 分钟一只）

1. 点击「Text to Model」输入框
2. 粘贴下面的提示词（以三只猫为例，可改形容词）
3. 点生成，等 30 秒 ~ 1 分钟

**提示词模板**（英文效果好）：

| 猫 | 提示词 |
|---|---|
| 大橘 | A cute chibi orange tabby cat, chubby round body, big head, small legs, orange fur with darker stripes, happy squinting eyes, low poly or stylized, 3D game character, full body, standing pose, centered |
| 夜瞳 | A cute chibi black cat, slim body, big head, purple glowing eyes, mysterious look, stylized, 3D game character, full body, standing pose, centered |
| 云朵 | A cute chibi ragdoll white fluffy cat, big head, blue eyes, fluffy fur, gentle smile, stylized, 3D game character, full body, standing pose, centered |

## 3. 下载模型（1 分钟）

1. 生成完成后点开模型详情
2. 点 Download → 选 **GLB** 格式（Godot 直接支持）
3. 保存到：`D:\ai_soft\dsh\miaoxing\assets\models3d\tripo\cat_daju.glb`（对应命名 cat_daju / cat_yetong / cat_yunduo）
4. 或者随便存，把文件拖到对话里发给我

## 4. 我的工作

- 把 GLB 导入 Godot
- 调整大小/角度/材质
- 渲染成透明底精灵图，接入游戏
- 每只猫 5 分钟内完成

## 常见问题

- **模型姿势奇怪？** 提示词里加 "standing pose, T-pose"
- **面数太多？** Tripo 有 Low-poly 选项，选它更省性能
- **额度用完？** 每天重置；先做三只首发猫就够了

---

## 国内替代工具（tripo3d.ai 打不开时用）

任选一个，都是国内可直连的中文 AI 3D 生成工具，用法与 Tripo 相同（输入描述 → 生成模型 → 下载 GLB/GLTF）：

1. **Meshy（首选）**：https://www.meshy.ai —— 上海团队，中文界面，新用户有免费积分；Text to 3D 或 Image to 3D 都行。
2. **Rodin（备选）**：https://hyper3d.ai —— 国内公司 Hyper3D，手机号注册，有免费生成次数。
3. **腾讯混元 3D**：通过腾讯云官网进入混元产品页（需腾讯云账号，免费额度）。

提示词沿用正文里的三只猫提示词，把「Q版卡通」风格词保留即可。
下载时优先选 **GLB** 格式（无 GLB 就选 GLTF/OBJ+贴图，发我转换）。
