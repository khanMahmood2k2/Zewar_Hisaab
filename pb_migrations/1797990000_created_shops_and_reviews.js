/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  // 1. Create `gold_shops` collection
  const shops = new Collection({
    "name": "gold_shops",
    "type": "base",
    "system": false,
    "listRule": "",
    "viewRule": "",
    "createRule": "@request.auth.id != \"\"",
    "updateRule": "added_by = @request.auth.id",
    "deleteRule": "added_by = @request.auth.id",
    "indexes": [
      "CREATE INDEX idx_gold_shops_city ON gold_shops (city)"
    ],
    "fields": [
      {
        "autogeneratePattern": "[a-z0-9]{15}",
        "hidden": false,
        "id": "text3208210256",
        "max": 15,
        "min": 15,
        "name": "id",
        "pattern": "^[a-z0-9]+$",
        "primaryKey": true,
        "required": true,
        "system": true,
        "type": "text"
      },
      {
        "name": "name",
        "type": "text",
        "required": true,
        "min": 2,
        "max": 120
      },
      {
        "name": "city",
        "type": "text",
        "required": true,
        "min": 2,
        "max": 60
      },
      {
        "name": "address",
        "type": "text",
        "required": false,
        "max": 250
      },
      {
        "name": "latitude",
        "type": "number",
        "required": true
      },
      {
        "name": "longitude",
        "type": "number",
        "required": true
      },
      {
        "name": "phone",
        "type": "text",
        "required": false,
        "max": 40
      },
      {
        "name": "added_by",
        "type": "relation",
        "collectionId": "_pb_users_auth_",
        "maxSelect": 1,
        "required": false,
        "cascadeDelete": false
      },
      {
        "hidden": false,
        "id": "autodate2990389176",
        "name": "created",
        "onCreate": true,
        "onUpdate": false,
        "type": "autodate"
      },
      {
        "hidden": false,
        "id": "autodate3332085495",
        "name": "updated",
        "onCreate": true,
        "onUpdate": true,
        "type": "autodate"
      }
    ]
  });

  app.save(shops);

  // 2. Create `shop_reviews` collection
  const reviews = new Collection({
    "name": "shop_reviews",
    "type": "base",
    "system": false,
    "listRule": "",
    "viewRule": "",
    "createRule": "@request.auth.id != \"\" && @request.body.reviewer = @request.auth.id",
    "updateRule": "reviewer = @request.auth.id",
    "deleteRule": "reviewer = @request.auth.id",
    "indexes": [
      "CREATE INDEX idx_shop_reviews_shop ON shop_reviews (shop)"
    ],
    "fields": [
      {
        "autogeneratePattern": "[a-z0-9]{15}",
        "hidden": false,
        "id": "text3208210256",
        "max": 15,
        "min": 15,
        "name": "id",
        "pattern": "^[a-z0-9]+$",
        "primaryKey": true,
        "required": true,
        "system": true,
        "type": "text"
      },
      {
        "name": "shop",
        "type": "relation",
        "collectionId": shops.id,
        "maxSelect": 1,
        "required": true,
        "cascadeDelete": true
      },
      {
        "name": "reviewer",
        "type": "relation",
        "collectionId": "_pb_users_auth_",
        "maxSelect": 1,
        "required": true,
        "cascadeDelete": false
      },
      {
        "name": "reviewer_name",
        "type": "text",
        "required": false,
        "max": 100
      },
      {
        "name": "rating",
        "type": "number",
        "required": true,
        "min": 1,
        "max": 5
      },
      {
        "name": "comment",
        "type": "text",
        "required": false,
        "max": 1000
      },
      {
        "hidden": false,
        "id": "autodate2990389176",
        "name": "created",
        "onCreate": true,
        "onUpdate": false,
        "type": "autodate"
      },
      {
        "hidden": false,
        "id": "autodate3332085495",
        "name": "updated",
        "onCreate": true,
        "onUpdate": true,
        "type": "autodate"
      }
    ]
  });

  app.save(reviews);

  // 3. Seed well-known Pakistani Sarafa Bazaars / gold markets so the map has pins immediately.
  const seedShops = [
    {
      name: "Rang Mahal Sarafa Bazaar",
      city: "Lahore",
      address: "Shah Alam / Rang Mahal, Walled City, Lahore",
      latitude: 31.5761,
      longitude: 74.3168,
    },
    {
      name: "Liberty Market Jewellers",
      city: "Lahore",
      address: "Liberty Roundabout, Gulberg III, Lahore",
      latitude: 31.5112,
      longitude: 74.3414,
    },
    {
      name: "Saddar Sarafa Bazaar",
      city: "Karachi",
      address: "Sarafa Bazaar, Saddar / Mithadar, Karachi",
      latitude: 24.8532,
      longitude: 67.0011,
    },
    {
      name: "Tariq Road Gold Market",
      city: "Karachi",
      address: "PECHS Block 2, Tariq Road, Karachi",
      latitude: 24.8719,
      longitude: 67.0595,
    },
    {
      name: "Jinnah Super Jewellers (F-7)",
      city: "Islamabad",
      address: "Bhittai Road, F-7 Markaz, Islamabad",
      latitude: 33.7215,
      longitude: 73.0561,
    },
    {
      name: "F-10 Markaz Gold Market",
      city: "Islamabad",
      address: "F-10 Markaz, Islamabad",
      latitude: 33.6946,
      longitude: 73.0126,
    },
    {
      name: "Sarafa Bazaar (Raja Bazaar)",
      city: "Rawalpindi",
      address: "Bara Market / Sarafa Bazaar, Rawalpindi",
      latitude: 33.6138,
      longitude: 73.0585,
    },
    {
      name: "Sarafa Bazaar Faisalabad",
      city: "Faisalabad",
      address: "Clock Tower / Katchery Bazaar, Faisalabad",
      latitude: 31.4187,
      longitude: 73.0791,
    },
    {
      name: "Hussain Agahi Sarafa Bazaar",
      city: "Multan",
      address: "Hussain Agahi Road, Multan",
      latitude: 30.1978,
      longitude: 71.4697,
    },
    {
      name: "Qissa Khwani Sarafa Bazaar",
      city: "Peshawar",
      address: "Andar Shehr / Qissa Khwani, Peshawar",
      latitude: 34.0080,
      longitude: 71.5681,
    },
    {
      name: "Liaquat Bazaar Jewellers",
      city: "Quetta",
      address: "Liaquat Bazaar, Quetta",
      latitude: 30.1841,
      longitude: 67.0014,
    },
  ];

  for (const s of seedShops) {
    const rec = new Record(shops);
    rec.set("name", s.name);
    rec.set("city", s.city);
    rec.set("address", s.address);
    rec.set("latitude", s.latitude);
    rec.set("longitude", s.longitude);
    rec.set("phone", "");
    app.save(rec);
  }
}, (app) => {
  try {
    app.delete(app.findCollectionByNameOrId("shop_reviews"));
  } catch (_) {}
  try {
    app.delete(app.findCollectionByNameOrId("gold_shops"));
  } catch (_) {}
});
