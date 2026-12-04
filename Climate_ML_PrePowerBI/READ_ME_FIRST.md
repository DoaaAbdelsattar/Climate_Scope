# Climate ML — خطوات التشغيل قبل Power BI

الحزمة دي مستقلة وإضافية على `ClimateWarehouse_dw`. ملفات الـWarehouse 01–04 وملف Analysis المرفقين لم يتغيروا. بصماتهم موثقة في `WAREHOUSE_COMPATIBILITY.json`.

ابدأ بنسخة الحزمة دي بدل خلط ملفاتها مع الحزمة القديمة. الكود والـComments داخل الـNotebooks بالإنجليزي.

## ترتيب التشغيل على جهازك

### 1. فك الضغط واختار الـKernel

فك الضغط في:

```text
D:\grad project DEPI\source\Climate_ML_PrePowerBI
```

افتح **الفولدر نفسه** في VS Code، واختار Python environment الخاصة بالمشروع من Select Kernel. نسخة الـ Clustering فقط: Notebookين للتحليل (00 EDA و01 Clustering)، ومعاهم Notebook للاستخراج وNotebook للتحقق. Notebooks الـ Driver والـ Growth/Anomaly اتشالوا من الحزمة.

في Terminal الخاص بنفس الـenvironment:

```powershell
python -m pip install -r requirements.txt
```

استخدم `python -m pip` لتجنب مشكلة pip launcher اللي حصلت عندك. الحزمة لا تحتوي على environment منسوخة. Python 3.12 مناسب للنسخة المختبرة. ODBC Driver 18 مطلوب على Windows للقراءة من SQL؛ تثبيت pyodbc وحده لا يثبت الـDriver.

### 2. جهز الـWarehouse

لو عندك تحديث مصادر لم يتم تحميله، شغّل نسخك الحالية من 01 ثم 02 ثم 03 ثم 04. لو الـDW محدثة بالفعل لا تحتاج تعيدها لمجرد تشغيل ML.

راجع `config.json`:

```json
{
  "server": ".\\SQLEXPRESS",
  "database": "ClimateWarehouse_dw",
  "driver": "ODBC Driver 18 for SQL Server",
  "trust_server_certificate": true
}
```

الاتصال Windows Authentication من غير SQL password. استخدم نفس Server name اللي بيشتغل في SSMS. إعداد TrustServerCertificate مناسب للشهادة المحلية المستخدمة في مشروعك؛ لاتصال production استخدم شهادة موثوقة واضبطه false.

### 3. أنشئ الـView مرة واحدة

في SSMS افتح وشغّل **الملف كاملًا**:

```text
sql/00_Create_ML_View.sql
```

بيعمل `gold.vw_ML_CountryYear`، بنفس الأعمدة الـ11 ونفس نطاق Country وISO3 و1990+. لا يملأ NULL، ولا يغيّر Gold tables. تشغيله تاني مسموح. يطبع عدد الصفوف والدول والسنين وأول صفوف.

الـ7,019 صف و195 دولة أرقام النسخة المرجعية، وليست شرطًا ثابتًا لأي تحديث مستقبلي. الحسابات الحالية مصممة لفترات ثابتة موثقة، منها Profiles 2023 وWarming 2005–2023.

المستخدم يحتاج SELECT على الـView وVIEW DEFINITION عليها. المستخدم اللي بيشغل إنشاء الـView يحتاج صلاحيات الإنشاء المناسبة. ما تعملش Warehouse refresh بالتزامن مع الاستخراج؛ القراءة تستخدم SERIALIZABLE وقد تنتظر عمليات الكتابة.

### 4. اعمل Snapshot جديدة من SQL

افتح `00_Extract_Snapshot.ipynb` واعمل Run All. سيب:

```python
SOURCE_MODE = "sql"
```

كل تشغيل ينشئ فولدر جديد مثل:

```text
runs/<RunID>/data/
```

ويحفظ CSV الإدخال، ND-GAIN المرفق، Provenance وإصدارات المكتبات. `active_run.json` يشير إلى التشغيل ده. الاستخراج لا يكتب إلى الـDW.

الـProvenance يسجل وقت UTC، عدد الصفوف والدول، نطاق السنين، Hash الملفات، تعريف الـView، كود الـNotebooks والـHelper، Seeds وإصدارات المكتبات. SQL extraction مسجل كمصدر sql؛ بيانات PBIX القديمة موجودة في reference فقط للمقارنة/الاختبار.

الملفات مجمدة بواسطة الـWorkflow: لا تستبدلها الأدوات وتتحقق من بصماتها قبل كل Notebook. ليست WORM أو حماية من Administrator يغيّر الملفات والبصمات معًا.

### 5. شغّل الأربع Notebooks

اعمل Run All لكل واحدة بالترتيب:

```text
00_EDA_Insights.ipynb
01_Country_Clustering.ipynb
```

كل Notebook تعرض RunID ومصدر وتاريخ البيانات في البداية. سيب `RUN_ID = None` لاستخدام active_run.json، أو اكتب نفس RunID صراحة في الاتنين لو شغال على أكتر من نسخة. لا تبدأ استخراجًا جديدًا وسط تشغيل الاتنين.

كل واحدة بتقرأ نفس Snapshot بنفسها وتكتب داخل `runs/<RunID>/results`. آخر Cell تسجل Receipt ببصمات ملفاتها. ما تتخطاش الـCell دي. الـ7 CSV موزعين: EDA واحد وClustering ستة.

تعديل المدخلات أو كود أي Notebook أو المكتبات بعد الاستخراج يوقف التشغيل. الحل: راجع التغيير ثم أنشئ Snapshot/Run جديدة. حفظ Outputs جديدة داخل Notebook لا يغيّر Code hash.

### 6. تحقّق وجهز التسليم

شغّل `04_Validate_Export.ipynb` بالكامل. مش هيعمل Publish إلا لو الأربع خلصوا ونجحت الفحوص.

بيفحص العقود والبصمات وRunID والـModelVersion، تكرار المفاتيح، تغطية الدول، مصالحة أعداد الـClusters وMedians، توافق معاملات الـDriver، حساب نمو CO2، وتوافق Flags مع الـThresholds. ملفات النتائج لا يتم تعويضها من تشغيل قديم.

المخرج:

```text
runs/<RunID>/delivery/
```

يضم الـ7 CSV و`ml_run.csv` و`ml_files.csv` و`provenance.json`. كل CSV UTF-8 BOM وCRLF ومن غير index. المخرجات الأساسية الثلاثة احتفظت بنفس أسماء الأعمدة المتفق عليها. ModelVersion الجديد `climate-ml-v2`.

بعد Finalize، ملفات التشغيل تعتبر نهائية. إعادة Notebook موديل تتطلب Run جديدة. إعادة Notebook التحقق مسموحة إذا لم تتغير الملفات.

### 7. حمّل نتائج SQL

افتح `sql/05_ML_Load.sql`. عدّل **سطر واحد فقط**:

```sql
DECLARE @MLFolder NVARCHAR(500) = N'D:\grad project DEPI\source\Climate_ML_PrePowerBI\runs\ACTUAL_RUN_ID\delivery\';
```

انسخ مسار delivery اللي طبعته Notebook التحقق، وحطّه بين الاقتباس. شغّل الملف كاملًا في SSMS.

بيقرأ الملفات من منظور جهاز وخدمة SQL Server، وليس Python. الخدمة تحتاج Read permission على فولدر delivery. لو Error Access denied، ادي حساب خدمة SQL Server المحدد Read على الفولدر. اتصال Windows Authentication لا يضمن وحده إن خدمة SQL تقدر تقرأ الملفات.

الـLoader يتحقق من SHA-256 للـManifest ولكل CSV، عدد الصفوف، المفاتيح، ISO3 والسنين، توافق الـModelVersion والنتائج الأساسية. ثم TRUNCATE + reload لجداول `gold.ML*` في Transaction واحدة. أي فشل يرجع التحميل السابق. لا يحذف أو يغيّر جداول الـWarehouse أو أعمدتها.

التشغيل المتكرر لنفس delivery مسموح. كل تحميل ناجح يمثل تشغيل ML واحد حالي؛ تاريخ التشغيلات محفوظ في فولدرات runs، وليس صفوف History في هذه الجداول. Loader يرفض source_mode=reference عمدًا.

### 8. الاختبار النهائي قبل Power BI

شغّل:

```text
sql/06_Validate_ML.sql
```

المطلوب:

- `MLRunMetadata` فيها صف واحد وSourceMode=sql، وRunID نفس اللي شغلت عليه الأربع.
- فحوص Duplicate ISO3 وUnknown ISO3 وNULL ClusterID ترجع صفر صفوف.
- عدد صفوف كل جدول يطابق MLFileAudit.
- أحجام الـCluster profiles تطابق Assignments.
- نتائج النمو تعرض الـBaseline وMAE وTest R² كما هي، حتى لو R² سالب.

لو ظهرت رسالة نجاح هنا، يبقى جزء ما قبل Power BI اكتمل على جهازك. SQL Server عندك غير متاح لبيئة إعداد الحزمة؛ التنفيذ الفعلي للـView وBULK INSERT لازم يتم محليًا، وليس شيئًا تم ادعاء نجاحه هنا.

## شرح الـ Notebooks وحدود النتائج

| Notebook      | الوظيفة                                                                | أهم حدود التفسير                                                                                                                                                                            |
| ------------- | ----------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 00 EDA        | Missingness، Coverage، توزيعات وCorrelations                        | ارتباطات العينة وليست سببية؛ السنوات ليست بنفس التغطية                                                                                                     |
| 01 Clustering | سبع Features، Logs وStandardScaler، K-Means، ARI، Ward، DBSCAN، PCA | Peer profiles وليست ترتيب خطر مناخي. K=4 قرار تفسيري؛ K=2 أفضل عدديًا في المرجع. إعادة التدريب قد تغيّر العضوية والأسماء |

Features الـClustering: CO2/person وCO2/GDP لسنة 2023، التغيّر الكلي 2013–2023، Renewable electricity share وND-GAIN وAccess لسنة 2023، Warming slope 2005–2023. Logs لمؤشري CO2، ثم StandardScaler. في اختبارات 80% يعاد fit للـScaler داخل العينة. Full-sample fit النهائي وصفي وليس supervised train/test.

ND-GAIN fallback المرفق ثابت في كل Run وتتم مقارنة درجته مع Gold عند توافر المصدرين. أي اختلاف أكبر من دقة المقارنة يوقف الـClustering للمراجعة. تغيير إصدار ND-GAIN يتطلب تحديثًا موثقًا للمرجع وبصمته، وليس استبدال الملف بصمت.

درجات الحرارة والنسب والـND-GAIN والـCoefficients ودرجات التقييم لا يتم جمعها عبر السنين. CO2/GDP وحدته kg CO2 لكل constant 2021 PPP international dollar، CO2/person بالطن، الكهرباء للفرد kWh، والنمو والأخطاء بالنقاط المئوية. معامل +10 pp renewable share يختلف عن +10% نسبي.

## الصفحتين اللي هنبنيهم بعد كده

- Country Profiles: Assignments + Features + Profiles + Exclusions؛ Selection ومقارنة الخوارزميات لتفاصيل المنهجية.
- صفحة 6 (التوقع): مش جزء من الحزمة دي. هتتبني من Notebooks توقع منفصلة بعد مرحلة Data Readiness.
- Footer: RunID وSnapshotUTC وProfileYear من `gold.MLRunMetadata`. بصمة SnapshotSHA256 كاملة في Data/Methods.

فيه 7 جداول نتائج لأن الـGrains مختلفة، ومعاهم `gold.MLRunMetadata` و`gold.MLFileAudit`. لا تحتاج تحمل كل جدول في صفحة التقرير. التفاصيل والعقود في `DATA_DICTIONARY.csv`.

Power BI connection سيكون على gold.ML*، وليس مسارات Snapshot. لا توجد إعدادات Power BI داخل الحزمة دي. تحديث الـWarehouse وحده لا يشغل ML تلقائيًا: يلزم Extraction ثم الاتنين (00 و01) ثم Validation ثم SQL Load، وبعدها Power BI Refresh يدويًا. لو الـDW اتحدثت بعد Run ML، يجب إظهار تاريخ النسخة وعدم تقديمها كأنها تعكس آخر تحديث للـDW.

## تسليم زميلك

ابعت فولدر delivery كاملًا مع 05_ML_Load.sql و06_Validate_ML.sql. عنده Warehouse محدثة أولًا؛ يغير @MLFolder فقط ثم يشغل 05 وبعده 06. لا يحتاج Python أو الـNotebooks لتحميل النتائج. ISO3 هو الربط بالدول؛ الـModelVersion وحدها ليست تعريف تشغيل فريدًا، استخدم RunID.

## لو اختبار Offline فقط

تقدر تستخدم SOURCE_MODE="reference" في Notebook الاستخراج، ثم تشغل 00 و01 والتحقق. ده يعيد تجربة بيانات الـPBIX المرفقة، ويظهر بوضوح كـreference؛ SQL loader يرفضه. لا تسميه استخراجًا من SQL عندك.

النتائج المرجعية المتوقعة للتحقق فقط: 166 دولة ضمن Clusters (بأحجام 39/31/44/52) و29 مستبعدة. قيم النسخة الجديدة من SQL يمكن تختلف بسبب تغير البيانات.

## مراجع التنفيذ

- https://learn.microsoft.com/en-us/sql/t-sql/statements/create-view-transact-sql
- https://learn.microsoft.com/en-us/sql/t-sql/statements/bulk-insert-transact-sql
- https://learn.microsoft.com/en-us/sql/t-sql/language-elements/transactions-transact-sql
- https://learn.microsoft.com/en-us/power-query/connectors/sql-server

## ملاحظة مهمة بعد حذف Driver وGrowth/Anomaly

- `05_ML_Load.sql` بقى يحمّل 7 جداول فقط (Clustering + Data Coverage + MLRunMetadata + MLFileAudit). **مش بيلمس** جداول `gold.MLDriver*` و`gold.MLAnomaly*` و`gold.MLGrowth*` اللي اتحملت قبل كده؛ هتفضل موجودة بالقيم القديمة من الـRun القديم.
- بعد أول تحميل بالنسخة دي، `gold.MLRunMetadata` هيشير للـRun الجديد، بينما جداول Driver/Anomaly القديمة من Run تاني. لو لسه فيه صفحة Power BI بتعرضها، لا تعرض الـRunID في الـFooter كأنه بيغطيها. الأنظف إنك تشيل الـVisuals دي أو تسيب الجداول من غير استخدام.
- `csv_contracts.py` لسه فيه عقود الـ18 ملف عمدًا (للرجوع لاحقًا)، لكن التحقق بيستخدم الـ7 ملفات النشطة فقط.
- تغيير `ml_pipeline.py` والـNotebooks غيّر الـCode hashes، فلازم تعمل **Extraction جديدة** (00_Extract_Snapshot) قبل ما تشغل 00 و01. أي Run قديم مش هيتقبل بالكود الجديد.
- شغّلت الحزمة دي end-to-end على بيانات الـ snapshot بتاعتك في وضع Reference للاختبار فقط: 166 دولة، الأحجام 39/31/44/52، 29 مستبعدة، والـDelivery طلع 7 CSV. الـSQL (05 و06) اتعدلوا ونُفحصوا بمراجعة الكود فقط، **وما اتنفذوش على SQL Server**، فشغّلهم عندك وراجع النتيجة.
