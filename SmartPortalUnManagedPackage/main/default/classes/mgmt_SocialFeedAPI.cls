@RestResource(urlMapping='/mgmt_SocialFeedAPI/*')
global with sharing class mgmt_SocialFeedAPI {
    @TestVisible private static List<Integration_API__mdt> testConfigs;

    // ---------- MAIN ENTRY: one call returns every active platform ----------
    @HttpPost
    global static void getFeed() {
        RestResponse out = RestContext.response;
        out.addHeader('Content-Type', 'application/json');

        List<Object> posts = new List<Object>();
        Map<String, String> platforms = new Map<String, String>();

        // Only records with Is Active checked (SOQL, so the long token is not cut off)
        List<Integration_API__mdt> configs = testConfigs != null ? testConfigs : [
            SELECT DeveloperName, api_URL__c, api_Token__c, api_Version__c,
                   Account_Id__c, Max_Records__c, Fetch_Images__c
            FROM Integration_API__mdt
            WHERE Is_Active__c = true
        ];

        for (Integration_API__mdt cfg : configs) {
            String name = cfg.DeveloperName.toLowerCase();
            try {
                if (name == 'linkedin') {
                    posts.addAll(getLinkedIn(cfg));
                } else if (name == 'youtube') {
                    posts.addAll(getYouTube(cfg));
                } else {
                    // Later: add instagram / facebook here
                    platforms.put(name, 'error: not supported yet');
                    continue;
                }
                platforms.put(name, 'ok');
            } catch (Exception e) {
                // One platform failing never breaks the others
                platforms.put(name, 'error: ' + e.getMessage());
            }
        }

        out.statusCode = 200;
        out.responseBody = Blob.valueOf(JSON.serialize(new Map<String, Object>{
            'posts' => posts,
            'platforms' => platforms
        }));
    }

    // ---------- LINKEDIN ----------
    private static List<Object> getLinkedIn(Integration_API__mdt cfg) {
        String base = cfg.api_URL__c.trim().removeEnd('/');

        Map<String, String> headers = new Map<String, String>{
            'Authorization' => 'Bearer ' + cfg.api_Token__c.trim(),
            'X-Restli-Protocol-Version' => '2.0.0',
            'Linkedin-Version' => cfg.api_Version__c.trim()
        };

        Integer count = cfg.Max_Records__c == null ? 10 : Integer.valueOf(cfg.Max_Records__c);

        Map<String, Object> body = callGet(
            base + '/posts?q=author&sortBy=CREATED&count=' + count
            + '&author=' + EncodingUtil.urlEncode('urn:li:organization:' + cfg.Account_Id__c.trim(), 'UTF-8'),
            headers, 'LinkedIn');

        List<Object> result = new List<Object>();

        for (Object item : (List<Object>) body.get('elements')) {
            Map<String, Object> post = (Map<String, Object>) item;

            // LinkedIn gives time in milliseconds, convert to ISO date
            Long ms = Long.valueOf(String.valueOf(post.get('publishedAt')));
            String published = Datetime.newInstance(ms).formatGmt('yyyy-MM-dd\'T\'HH:mm:ss\'Z\'');

            // Image only if Fetch Images is checked
            String image = null;
            if (cfg.Fetch_Images__c == true) {
                String urn = imageUrnOf(post);
                if (urn != null) {
                    image = getLinkedInImage(base, urn, headers);
                }
            }

            result.add(new Map<String, Object>{
                'id'          => 'li-' + post.get('id'),
                'source'      => 'linkedin',
                'publishedAt' => published,
                'text'        => post.get('commentary'),
                'url'         => 'https://www.linkedin.com/feed/update/' + post.get('id'),
                'image'       => image,
                'likes'       => null
            });
        }
        return result;
    }

    private static String getLinkedInImage(String base, String urn, Map<String, String> headers) {
        try {
            Map<String, Object> data = callGet(
                base + '/images/' + EncodingUtil.urlEncode(urn, 'UTF-8'), headers, 'LinkedIn image');
            return (String) data.get('downloadUrl');
        } catch (Exception e) {
            return null; // a missing image should not fail the whole feed
        }
    }

    // First image of a post: single image, article thumbnail, or first of a multi-image post
    private static String imageUrnOf(Map<String, Object> el) {
        Object contentObj = el.get('content');

        if (!(contentObj instanceof Map<String, Object>)) {
            return null;
        }

        Map<String, Object> content = (Map<String, Object>) contentObj;

        // Single image
        Object mediaObj = content.get('media');
        if (mediaObj instanceof Map<String, Object>) {
            Object id = ((Map<String, Object>) mediaObj).get('id');
            if (id instanceof String && ((String) id).startsWith('urn:li:image:')) {
                return (String) id;
            }
        }

        // Article thumbnail
        Object articleObj = content.get('article');
        if (articleObj instanceof Map<String, Object>) {
            Object thumbnail = ((Map<String, Object>) articleObj).get('thumbnail');
            if (thumbnail instanceof String && ((String) thumbnail).startsWith('urn:li:image:')) {
                return (String) thumbnail;
            }
        }

        // Multi-image post
        Object multiObj = content.get('multiImage');
        if (multiObj instanceof Map<String, Object>) {
            Object imagesObj = ((Map<String, Object>) multiObj).get('images');
            if (imagesObj instanceof List<Object>) {
                for (Object imageObj : (List<Object>) imagesObj) {
                    if (!(imageObj instanceof Map<String, Object>)) {
                        continue;
                    }
                    Object id = ((Map<String, Object>) imageObj).get('id');
                    if (id instanceof String && ((String) id).startsWith('urn:li:image:')) {
                        return (String) id;
                    }
                }
            }
        }

        return null;
    }

    // ---------- YOUTUBE ----------
    private static List<Object> getYouTube(Integration_API__mdt cfg) {
        String base = cfg.api_URL__c.trim().removeEnd('/');
        String key = EncodingUtil.urlEncode(cfg.api_Token__c.trim(), 'UTF-8');
        Integer limitCount = cfg.Max_Records__c == null ? 24 : Math.min(Integer.valueOf(cfg.Max_Records__c), 50);

        // Call 1: latest videos of the uploads playlist (Account Id = playlist id)
        Map<String, Object> playlist = callGet(
            base + '/playlistItems?part=snippet&maxResults=' + limitCount
            + '&playlistId=' + EncodingUtil.urlEncode(cfg.Account_Id__c.trim(), 'UTF-8')
            + '&key=' + key,
            new Map<String, String>(), 'YouTube');

        List<Map<String, Object>> snippets = new List<Map<String, Object>>();
        List<String> videoIds = new List<String>();

        for (Object item : (List<Object>) playlist.get('items')) {
            Map<String, Object> snippet = (Map<String, Object>) ((Map<String, Object>) item).get('snippet');
            Map<String, Object> resource = (Map<String, Object>) snippet.get('resourceId');
            String title = (String) snippet.get('title');

            if (resource == null || title == 'Private video' || title == 'Deleted video') {
                continue;
            }
            snippets.add(snippet);
            videoIds.add((String) resource.get('videoId'));
        }

        List<Object> result = new List<Object>();
        if (videoIds.isEmpty()) {
            return result;
        }

        // Call 2: views + duration for all videos in one request
        Map<String, Object> details = callGet(
            base + '/videos?part=contentDetails,statistics&id=' + String.join(videoIds, ',')
            + '&key=' + key,
            new Map<String, String>(), 'YouTube');

        Map<String, Map<String, Object>> detailsById = new Map<String, Map<String, Object>>();
        for (Object item : (List<Object>) details.get('items')) {
            Map<String, Object> video = (Map<String, Object>) item;
            detailsById.put((String) video.get('id'), video);
        }

        for (Integer i = 0; i < snippets.size(); i++) {
            Map<String, Object> snippet = snippets[i];
            String videoId = videoIds[i];
            Map<String, Object> video = detailsById.get(videoId);

            Object views = null;
            Object duration = null;
            if (video != null) {
                views = ((Map<String, Object>) video.get('statistics')).get('viewCount');
                duration = ((Map<String, Object>) video.get('contentDetails')).get('duration');
            }

            Object channel = snippet.get('videoOwnerChannelTitle');
            if (channel == null) {
                channel = snippet.get('channelTitle');
            }

            result.add(new Map<String, Object>{
                'id'          => 'yt-' + videoId,
                'videoId'     => videoId,
                'source'      => 'youtube',
                'publishedAt' => snippet.get('publishedAt'),
                'channel'     => channel,
                'title'       => snippet.get('title'),
                'viewCount'   => views,
                'duration'    => duration,
                'thumbnail'   => bestThumbnail((Map<String, Object>) snippet.get('thumbnails'))
            });
        }
        return result;
    }

    private static String bestThumbnail(Map<String, Object> thumbs) {
        if (thumbs == null) return null;
        for (String size : new List<String>{ 'maxres', 'high', 'medium' }) {
            if (thumbs.containsKey(size)) {
                return (String) ((Map<String, Object>) thumbs.get(size)).get('url');
            }
        }
        return null;
    }

    // ---------- SHARED HELPER ----------
    // One place for every GET call. Throws a clear error if the API says no.
    private static Map<String, Object> callGet(String url, Map<String, String> headers, String label) {
        HttpRequest req = new HttpRequest();
        req.setEndpoint(url);
        req.setMethod('GET');
        for (String h : headers.keySet()) {
            req.setHeader(h, headers.get(h));
        }
        HttpResponse res = new Http().send(req);
        if (res.getStatusCode() != 200) {
            throw new CalloutException(label + ' returned HTTP ' + res.getStatusCode());
        }
        return (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
    }
}