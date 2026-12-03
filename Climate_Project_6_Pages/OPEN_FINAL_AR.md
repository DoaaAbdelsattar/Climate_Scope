# نسخة استكمال الملاحظات السبع

## افتحها

1. اقفل Power BI Desktop، وفك ZIP بالكامل في فولدر جديد.
2. افتح `Climate_Project_6_Pages/Final_Project_DEPI.pbip` من الفولدر الجديد.
3. اعمل Refresh باستخدام Windows Authentication لاتصال `.\SQLEXPRESS` / `ClimateWarehouse_dw` الموجود بالفعل.
4. بعد المراجعة، تقدر تعمل Save As إلى PBIX من Desktop. متغيّرش امتداد الملف يدويًا.

مش محتاج تشغّل Python أو SQL أو تعيد تحميل ملفات CSV.

## التعديلات

| الملاحظة | التنفيذ |
|---|---|
| Driver labels غامقة | Outside end بلون داكن على الخلفية البيضاء؛ أسماء مختصرة للتغييرات |
| CI مش ظاهر | جدول Estimate / 95% low / 95% high تحت رسم الـDrivers، ظاهر دائمًا |
| ترتيب الأحجام | Small ثم Middle ثم Large؛ بُعد Power BI صغير `MLEmitterSize` وعمود `SizeOrder` وعلاقة باتجاه واحد |
| فرق السيناريو | Data labels بمنزلتين على العمودين؛ المحور يبدأ من صفر لتجنب تضخيم الفرق |
| Sensitivity السالب | محور ظاهر من -10% إلى صفر، واتجاه غير مقلوب؛ الصفر مرجع واضح |
| لون Growth median | رمادي `#8A8D91` بدل الأحمر؛ Legend محفوظ |
| Footer وMethods | شريط محجوز داخل الـCanvas، وFooter ديناميكي كجدول صف واحد؛ Methods مخفية لها زر وصول واضح |

**فيه 6 صفحات Dashboard أساسية + صفحة ML Methods مخفية.** في وضع التعديل داخل Desktop، الصفحة المخفية قد تظهر كتَبويب باهت، وده طبيعي. لا تُعتبر Dashboard سابعة للعرض العادي.

## Methods والـFooter

زر **Methods** أسفل صفحتي 5 و6 يفتح صفحة التوثيق. داخل Desktop استخدم **Ctrl + Click** لتفعيل زر التنقل؛ عند عرض التقرير عادةً تكفي ضغطة عادية.

صفحة Methods فيها RunID وSnapshotUTC وProfileYear وModelVersion وSourceMode وعدد صفوف ودول الـSnapshot والبصمات الكاملة، وكلها مقروءة من `gold MLRunMetadata`. فيها أيضًا تعريفات الموديلات، assumptions، limitations، وقائمة الدول المستبعدة وأسبابها. زران للرجوع إلى صفحتي الـML.

تم تحويل Footer من Card قديمة إلى Table بصف واحد داخل نطاق `y=986..1054`، وتقليل ارتفاع الرسوم السفلية لحجز المساحة. البصمة المختصرة تظهر في Footer والكاملة في Methods، من غير تاريخ أو Hash ثابتين في الكود.

## الـCI والوحدات

الأعمدة الأصلية `AssociatedChangePct` و`CI95LowPct` و`CI95HighPct` مخزنة على مقياس 0–100. جدول الـCI يستخدم الـMeasures التي تقسم القيم على 100 ثم تطبق Percentage format؛ لا توجد قسمة أو ضرب إضافيان.

الحدود تخص الـassociation المقدّرة للتغيير المكتوب في الصف. ليست Prediction intervals أو causal effects أو توقعًا لسنة مستقبلية. سيناريو الدولة يبدأ من 2023 مع تثبيت باقي terms في المعادلة وحد أقصى 100% لحصة الكهرباء المتجددة.

## Scope الفلاتر

| الفلتر | يؤثر على |
|---|---|
| Page 5 — Explore a country | مدخلات الدولة والـProfile المعيّنة لها فقط |
| Page 5 — Compare a profile | Scatter، أحجام المجموعات، medians، والممثلين |
| Page 6 — Scenario country | عمودي Baseline/Scenario وكارت Scenario CO2 فقط |
| Page 6 — Renewables increase | حسابات الـScenario فقط |

الـDrivers والـCI والـSensitivity وTest metrics وAnomalies والـFooter تظل نتائج العينة الكاملة. لا يوجد Sync عام مع الصفحات 1–4، ولا Year filter على الـProfiles الثابتة لسنة 2023. تم تعريف تفاعلات الـSlicers صراحةً، وباقي التفاعلات NoFilter لمنع التداخل غير المقصود.

## اختبارات تعملها بعد الفتح

- [ ] Driver labels مقروءة، والـ95% interval ظاهرة في الجدول تحتها.
- [ ] أحجام الدول بالترتيب Small / Middle / Large.
- [ ] مصر أو الصين مع +0 pp: Baseline = Scenario.
- [ ] تغيير الدولة أو الزيادة لا يغيّر الـDriver estimates أو الـTest MAE أو جدول الـCI.
- [ ] عمودا Baseline وScenario عليهما أرقام، ومحورهما يبدأ من صفر.
- [ ] محور Sensitivity ظاهر، والقيم السالبة تُقرأ بالنسبة إلى الصفر.
- [ ] Growth median رمادي، والـLegend يميّزه عن baseline.
- [ ] RunID وSnapshot ظاهرين أسفل الصفحتين، وزر Methods يفتح التوثيق والـHashes الكاملة.
- [ ] الأربع صفحات الأصلية سليمة، ثم احفظ PBIX إذا أردت.

## نطاق التغيير والتحقق

ملفات الصفحات الأربع الأصلية محفوظة كما هي. لا تغيير في جداول SQL أو ملفات warehouse أو بيانات التدريب أو المقاييس الإحصائية الأصلية. أضيف داخل Power BI فقط عمود `ScenarioLabel`، وبُعد الترتيب `MLEmitterSize`، وجدول metadata helper وMeasure للتوثيق. الـM partitions الأصلية محفوظة.

تم فحص JSON حسب Microsoft schemas، ومراجع الحقول والمقاييس والأزرار، واتجاه تفاعلات الفلاتر، وتوحيد مقياس الـCI، ومقارنة hashes للصفحات الأصلية. **لم يُشغّل Desktop أو DAX engine لهذه النسخة داخل بيئة التجهيز؛ يلزم فحص الرسم والـRefresh محليًا.** تفاصيل الفحص في `FINAL_VALIDATION.json` و`REVIEW_CHECKS.json`.

مرجع Microsoft لأزرار التنقل واستخدام Ctrl + Click في Desktop:
https://learn.microsoft.com/en-us/power-bi/create-reports/desktop-buttons
