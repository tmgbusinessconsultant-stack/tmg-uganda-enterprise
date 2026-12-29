# Fuel Station Workspace
Tabs: Pumps | Shifts | Tanks
KPIs: Litres today, Expected sales, Cash variance, Low tanks
Pump: name, product (Petrol/Diesel/Kerosene), price/L, meter, tank capacity + level
Shift close: attendant, closing meter, cash + mobile + credit collected
  litres = closing - opening; expected = litres x price
  variance = collected - expected (shortage flagged red)
Tank: refill litres (capped at capacity), low warning <15%
Rules: closing meter cannot go backwards; tank deducted by litres sold
