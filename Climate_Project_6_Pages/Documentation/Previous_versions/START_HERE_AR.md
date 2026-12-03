# التقرير كامل — 6 صفحات

دي نسخة مشروع Power BI نفسه بعد استكمال صفحة 5 وإضافة صفحة 6. **مش محتاج تشغّل Python أو SQL جديد أو تعيد إنشاء Relationships.**

## افتحه كده

1. فك ZIP بالكامل في فولدر جديد، بعيد عن النسخة الأصلية.
2. افتح `Final_Project_DEPI.pbip` اللي جوه فولدر `Climate_Project_6_Pages` باستخدام Power BI Desktop. سيب فولدرَي `.Report` و`.SemanticModel` جنب الملف.
3. اعمل **Home > Refresh**. لو طلب credentials، اختار Windows Authentication لسيرفر `.\SQLEXPRESS` وقاعدة `ClimateWarehouse_dw`.
4. أول تحميل ممكن يستغرق شوية: نسخة التسليم لا تحتوي على model cache القديم، فلازم تستورد البيانات من قاعدة البيانات المحلية عندك.
5. راجع الصفحات 5 و6. بعد نجاح الفتح والـRefresh، اختار **File > Save As > Power BI Desktop (.pbix)** لو عايز ترجع تستخدم PBIX.

**ما تغيّرش امتداد PBIP إلى PBIX يدويًا.** الحفظ من Desktop هو اللي يعمل التحويل.

## اللي اتعمل

- الصفحات 1–4 محفوظة بملفاتها الأصلية، وكذلك الـTheme والـPower Query للجداول الموجودة. دي مش مراجعة جديدة لصحة تحليلات الصفحات القديمة.
- صفحة 5 الحالية اتكمّلت بعنوان **Beyond emissions: how do countries compare?**
- صفحة 6 اتضافت بعنوان **Which patterns can guide climate action?**
- اتستخدمت جداول الـ12 ML اللي حمّلتها بالفعل، بأسمائها الحالية `gold ML...`؛ مفيش نسخة ثانية من نفس الجداول.
- تم الاحتفاظ بـ`MLDimCountry` و`MLDimYear` والعلاقات اللي عملتها، واستكمال `MLMeasures` مع الحفاظ على الـMeasure الأولى.
- اتضافت 4 جداول مساعدة داخل Power BI فقط: `MLRenewablesIncrease`, `MLProfileMetric`, `MLScenarioStage`, `MLCountryRepresentativeness`.
- اتضافت علاقتان لـ`MLCountryRepresentativeness` من بُعد الدول ومن جدول الـProfiles. باقي العلاقات الأصلية محفوظة.
- **الـWarehouse وملفات 01–04 و05_ML_Load.sql لم يتم تعديلهم.**

## تستخدم الصفحتين إزاي؟

### صفحة 5 — Country profiles

- صف الكروت يبين حجم العينة، عدد الـProfiles، stability ARI، silhouette، وعدد الدول المستبعدة.
- **Explore a country** يبدأ بـChina لتكملة قصة الانبعاثات. يغيّر جدول مدخلات الدولة والـProfile المعين لها. المقارنة العامة بين الدول لا تتحول لعينة دولة واحدة.
- **Compare a profile** يفلتر المقارنات وممثل المجموعة بشكل مستقل. لو عايز تشوف الأربع مجموعات، امسح اختيار الـProfile من السليسر.
- الـScatter يبين CO2/person مقابل renewable electricity؛ الألوان تمثل المجموعات، وليست درجات خطر.
- جدول الـProfile medians يعرض القيم الأصلية، وجدول الدولة يعرض الـ7 inputs بالوحدات.
- ممثل كل Profile هو أقرب دولة للـcentroid بعد نفس log transformations وstandardization؛ مش أعلى أو أقل دولة انبعاثات، ومفيش شرط population لاختيار الممثل.
- `Separation margin` فرق مسافة لأقرب مجموعة أخرى ناقص مسافة المجموعة الحالية. **مش probability أو confidence score.**
- الدول المستبعدة وأسبابها موجودة في **Data view > gold MLClusterExclusions**. لو اخترت دولة مستبعدة، صفحة المدخلات تبين عدم اكتمال الـProfile؛ مش بنملأ النواقص بصفر.
- قيم الـProfiles تخص 2023، لكن growth feature يستخدم 2013–2023 وwarming trend يلخص فترة تاريخية. مفيش فلتر عام يجبر كل الـML على 2023.

### صفحة 6 — Drivers and review

- الـDrivers تعرض conditional associations للتغييرات المسماة: GDP/person +10%، renewable electricity +10 percentage points، electricity/person +10%.
- 95% coefficient-based intervals موجودة في الـtooltips؛ ليست prediction intervals أو ضمان أثر سياسة.
- اختر **Scenario country** و**Renewables increase | pp**. السيناريو يبدأ من profile سنة 2023، ويثبت باقي متغيرات المعادلة. ليس forecast لسنة مستقبلية ولا causal estimate.
- القيم الجديدة تتحسب باستخدام المعامل المسجل؛ الزيادة الفعلية مقيدة بما يمنع تخطي renewable share نسبة 100%.
- Country slicer مخصص للـScenario. لا يغير معاملات الـpanel أو الـtest errors أو جدول مراجعة العينة الكاملة.
- Test MAE وRMSE بوحدة **percentage points**، وR² المعروض هو **Test R² للنمو**. قاعدة growth median خسرت أمام no-growth baseline في النتائج المحفوظة؛ مفيش عرض لـR² مستويات CO2 كنجاح تنبؤي.
- قائمة الانحرافات تعرض flagged country-years فقط مرتبة حسب absolute deviation. الـBaseline المتوقع في نتائج التشغيل الحالية هو 0% growth. الـFlag إشارة للمراجعة الإحصائية، وليس إثبات كارثة أو سبب مناخي.

## فحص سريع بعد Refresh

الأرقام التالية من الـcache الفعلي اللي بعتّه، مش بيانات تجريبية. لو حدّثت ML tables إلى Run جديد، ممكن تتغير:

| الفحص | النتيجة المحفوظة في ملفك |
|---|---:|
| Countries profiled | 166 |
| Country profiles | 4 |
| Excluded countries | 29 |
| Countries in MLDimCountry | 195 |
| Reviewed country-years | 960 |
| Flagged country-years | 62 |
| No-growth baseline test MAE | نحو 6.34 pp |
| Growth-median test MAE | نحو 7.80 pp |

- اختبر إن +0 pp في صفحة 6 يرجّع نفس CO2/person الأساسي.
- تغيير China إلى Egypt يغيّر الـScenario ومدخلات الدولة، لكن model-level results تفضل ثابتة.
- كل Footer يعرض RunID وSnapshotUTC وProfileYear وجزء من SHA-256 من جدولك الفعلي، من غير تاريخ أو بصمة ثابتين في الكود.
- التفاصيل الفنية وفحوص المراجع موجودة في `CHANGE_REPORT.json` و`VALIDATION.json`.

## حدود التحقق

اتراجعت أسماء الجداول والأعمدة والمقاييس، وبنية PBIR JSON حسب Microsoft schemas، وحفظ الصفحات الأصلية، ومجاميع أحجام المجموعات وmedians ومفاتيح الدول في الـcache المرسل. **لم يتم تشغيل Power BI Desktop أو DAX engine هنا**؛ أول فتح وRefresh ورسم الـVisuals يحتاج تحقق محلي عندك. لو ظهر Error، ابعت نصه أو صورته عشان نصلّحه على نفس المشروع.

## تعديل الـ subtitles (نسخة 2)

اتصلّحت الـ subtitles الغلط (وحدات "Million tonnes" و"Top 10 countries" و"Forest area" و"sea-ice") في 26 visual على صفحتي 5 و6، وأُخفي subtitle الـ footer. ملفات الـ model والـ measures لم تتغير. باقي التحسينات (labels وCI وترتيب Emitter size وألوان وصفحة Methods) تتعمل من Desktop.
