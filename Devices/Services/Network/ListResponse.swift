/// List wrapper of the API (`/api-json`): `{ "count": 2, "data": [...] }`.
struct ListResponse<Item: Decodable>: Decodable {
    let count: Int
    let data: [Item]
}
