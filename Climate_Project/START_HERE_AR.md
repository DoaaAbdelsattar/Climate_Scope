# فتح النسخة المنضفة

1. فك ZIP في فولدر جديد مستقل. ما تعملش Replace فوق المشروع القديم؛ احتفظ بيه كنسخة احتياطية.
2. افتح `Final_Project_DEPI.pbip` من Power BI Desktop. افتح المشروع الجديد نفسه، مش PBIX قديم.
3. اعمل Refresh من قاعدة `ClimateWarehouse_dw` على SQL Server بتاعك. ملفات الـcache القديمة مش موجودة في النسخة دي، فـRefresh ضروري لتحميل الداتا.
4. افتح Model view: هتلاقي مخططين **Warehouse** و**Clustering**.

## إيه اتغير؟

- أول 4 صفحات وملفات الـvisuals بتاعتها محفوظين زي ما هم، واتراجعوا byte-for-byte.
- صفحة Clustering موجودة، وشيلنا Filter قديم خاص بالدولة الممثلة كان متساب على رسم عدد الدول.
- صفحة 6 القديمة الخاصة بالـDrivers وConditional scenarios اتشالت مع اعتمادياتها. النسخة الحالية فيها 5 صفحات، مش صفحة Forecast جديدة.
- شيلنا 13 جدول غير مستخدم من الـSemantic Model و56 ML measures قديمة، وسايبين 23 measure خاصة بالـClustering والـprovenance.
- شيلنا DAX query تجريبية قديمة كانت بتشير لأسماء جداول غير الموجودة في الموديل، وتقارير تعديلات قديمة.
- مفيش تغيير في جداول SQL Server، ولا حذف لبيانات أو تعديل SQL 01–04.

## المخططين بيعبروا عن إيه؟

**Warehouse:** جداول الـFacts والـDimensions الأصلية، وElecMix وMeasures وجداول اختيار السنة والترتيب. العلاقات الأصلية محفوظة.

**Clustering:** MLDimCountry مرتبط بـMLClusterFeatures وMLClusterExclusions على ISO3، وMLClusterProfiles مرتبط بـMLClusterFeatures على ClusterID. جداول اختيار عدد الـClusters وRun metadata والمقاييس المساعدة مستقلة حسب وظيفتها؛ مش محتاجة علاقات مصطنعة.

دول Layouts جوه نفس الـSemantic Model، مش قاعدتين بيانات أو SQL schemas جديدة. الجداول المخفية التلقائية الخاصة بالتواريخ محفوظة للتوافق ومش معروضة في المخططين.

## مراجعة بعد الفتح

- اتأكد إن أول 4 صفحات شغالة بعد Refresh.
- في Clustering، لو نفس الداتا القديمة: 166 دولة، 29 مستبعدة، و4 Profiles.
- افتح كل Slicer وجرّبه، واتأكد إن مفيش Visual عليه خطأ.
- لو عايز PBIX، اعمل Save As من Power BI Desktop بعد Refresh.

المراجعة هنا شملت تعريفات الملفات واعتمادياتها والعلاقات. عرض التقرير وRefresh الفعلي داخل Power BI Desktop محتاج يتعمل عندك؛ ما اتنفذش هنا.
