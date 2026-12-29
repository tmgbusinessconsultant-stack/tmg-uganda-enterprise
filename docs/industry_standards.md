# TMG Industry Standards Plan

13 industries: retail, pharmacy, restaurant, hardware, service, water,
custom, rentals, sacco, school, fuel, agriculture, logistics.

Architecture: core platform + industry template as configuration
(BusinessTypeConfig), never conditional code per industry.
4 screen families: analytical dashboards (Power BI/Few/NNg),
transactional (NNg operational/Material 3), forms (NNg forms/Material 3),
lists/hubs/admin (Material 3/NNg tables). Tokens/components shared.

Per-industry research protocol before building its screens:
1. Readings/units + precision + recorder role
2. Form fields + validation + regulator fields
3. Max 4 KPIs + direction-of-good + benchmark
4. Visual per KPI (family chart rules)
5. Exception alerts for boss
6. Sources cited in config comments

Order: retail, water, pharmacy, restaurant, hardware, sacco, rentals,
school, fuel, agriculture, logistics, service, custom.
Status: retail in progress (Boss dashboard reference design).