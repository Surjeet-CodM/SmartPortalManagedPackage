/**
 * @description test class for mgmt_SocialFeedAPI.
 * @createdDate - 16/11/2026
 * @createdBy - Surjeet
 * @LastModifiedDate -
 * @LastModifiedBy -
 */
/**
 * Test class for mgmt_SocialFeedAPI
 * ---------------------------------------------------------------
 * Covers: getFeed (entry point), LinkedIn feed + image lookup,
 *         YouTube feed + video details, unsupported platforms,
 *         and the "one platform fails, others still work" rule.
 *
 * Notes:
 *  - Custom metadata cannot be inserted in tests, so configs are
 *    built in memory and passed through mgmt_SocialFeedAPI.testConfigs.
 *  - All HTTP calls are answered by SocialMock, no real callouts.
 */
@isTest
private class mgmt_test_SocialFeedAPI {

    private static final String LI_BASE = 'https://api.linkedin.test/rest';
    private static final String YT_BASE = 'https://youtube.test/v3';

    // ---------------------------------------------------------
    // Mock: answers every callout based on the endpoint URL
    // ---------------------------------------------------------
    private class SocialMock implements HttpCalloutMock {
        Integer postsStatus   = 200;
        Integer imageStatus   = 200;
        Integer youtubeStatus = 200;
        Boolean allPrivate    = false;

        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            String url = req.getEndpoint();

            if (url.contains('/images/')) {
                res.setStatusCode(imageStatus);
                res.setBody(JSON.serialize(new Map<String, Object>{
                    'downloadUrl' => 'https://img.test/download.jpg'
                }));
            } else if (url.contains('/posts')) {
                res.setStatusCode(postsStatus);
                res.setBody(linkedInPostsJson());
            } else if (url.contains('/playlistItems')) {
                res.setStatusCode(youtubeStatus);
                res.setBody(allPrivate ? privateOnlyJson() : playlistJson());
            } else if (url.contains('/videos')) {
                res.setStatusCode(youtubeStatus);
                res.setBody(videoDetailsJson());
            } else {
                res.setStatusCode(404);
                res.setBody('{}');
            }
            return res;
        }
    }

    // ---------------------------------------------------------
    // Fake API payloads
    // ---------------------------------------------------------
    private static String linkedInPostsJson() {
        // 1) single image   2) article thumbnail   3) multi image (first entry is junk)
        // 4) text only post, no content at all
        List<Object> elements = new List<Object>{
            new Map<String, Object>{
                'id' => 'urn:li:share:1', 'publishedAt' => 1700000000000L, 'commentary' => 'Single image post',
                'content' => new Map<String, Object>{
                    'media' => new Map<String, Object>{ 'id' => 'urn:li:image:single' }
                }
            },
            new Map<String, Object>{
                'id' => 'urn:li:share:2', 'publishedAt' => 1700000100000L, 'commentary' => 'Article post',
                'content' => new Map<String, Object>{
                    'article' => new Map<String, Object>{ 'thumbnail' => 'urn:li:image:thumb' }
                }
            },
            new Map<String, Object>{
                'id' => 'urn:li:share:3', 'publishedAt' => 1700000200000L, 'commentary' => 'Multi image post',
                'content' => new Map<String, Object>{
                    'multiImage' => new Map<String, Object>{
                        'images' => new List<Object>{
                            'not a map',
                            new Map<String, Object>{ 'id' => 'urn:li:image:multi' }
                        }
                    }
                }
            },
            new Map<String, Object>{
                'id' => 'urn:li:share:4', 'publishedAt' => 1700000300000L, 'commentary' => 'Text only post'
            }
        };
        return JSON.serialize(new Map<String, Object>{ 'elements' => elements });
    }

    private static String playlistJson() {
        List<Object> items = new List<Object>{
            // normal video, owner title + maxres thumbnail
            snippetItem('First video', 'vid1', 'Owner Channel', null,
                new Map<String, Object>{ 'maxres' => new Map<String, Object>{ 'url' => 'https://yt.test/max.jpg' } }),
            // normal video, falls back to channelTitle + high thumbnail
            snippetItem('Second video', 'vid2', null, 'Fallback Channel',
                new Map<String, Object>{ 'high' => new Map<String, Object>{ 'url' => 'https://yt.test/high.jpg' } }),
            // private video, must be skipped
            snippetItem('Private video', 'vid3', 'X', null, null),
            // no resourceId, must be skipped
            new Map<String, Object>{ 'snippet' => new Map<String, Object>{ 'title' => 'No resource' } },
            // video without details and without any known thumbnail size
            snippetItem('Third video', 'vid4', 'Owner Channel', null, new Map<String, Object>())
        };
        return JSON.serialize(new Map<String, Object>{ 'items' => items });
    }

    private static String privateOnlyJson() {
        return JSON.serialize(new Map<String, Object>{
            'items' => new List<Object>{
                snippetItem('Private video', 'p1', 'X', null, null),
                snippetItem('Deleted video', 'p2', 'X', null, null)
            }
        });
    }

    private static Map<String, Object> snippetItem(String title, String videoId, String ownerTitle,
                                                   String channelTitle, Map<String, Object> thumbs) {
        Map<String, Object> snippet = new Map<String, Object>{
            'title'       => title,
            'publishedAt' => '2024-01-01T10:00:00Z',
            'resourceId'  => new Map<String, Object>{ 'videoId' => videoId }
        };
        if (ownerTitle != null)   snippet.put('videoOwnerChannelTitle', ownerTitle);
        if (channelTitle != null) snippet.put('channelTitle', channelTitle);
        if (thumbs != null)       snippet.put('thumbnails', thumbs);
        return new Map<String, Object>{ 'snippet' => snippet };
    }

    // Details exist only for vid1 and vid2, so vid4 covers the "no details" branch
    private static String videoDetailsJson() {
        return JSON.serialize(new Map<String, Object>{
            'items' => new List<Object>{
                videoDetail('vid1', '1500', 'PT5M'),
                videoDetail('vid2', '300',  'PT1H2M')
            }
        });
    }

    private static Map<String, Object> videoDetail(String id, String views, String duration) {
        return new Map<String, Object>{
            'id'             => id,
            'statistics'     => new Map<String, Object>{ 'viewCount' => views },
            'contentDetails' => new Map<String, Object>{ 'duration'  => duration }
        };
    }

    // ---------------------------------------------------------
    // Helpers
    // ---------------------------------------------------------
    private static Integration_API__mdt cfg(String devName, String url, Decimal maxRecords, Boolean images) {
        return new Integration_API__mdt(
            DeveloperName   = devName,
            api_URL__c      = url,
            api_Token__c    = 'token123',
            api_Version__c  = '202401',
            Account_Id__c   = '12345',
            Max_Records__c  = maxRecords,
            Fetch_Images__c = images
        );
    }

    // Calls the endpoint the same way Salesforce would and returns the parsed JSON
    private static Map<String, Object> callFeed(List<Integration_API__mdt> configs, SocialMock mock) {
        mgmt_SocialFeedAPI.testConfigs = configs;
        RestContext.request  = new RestRequest();
        RestContext.response = new RestResponse();
        Test.setMock(HttpCalloutMock.class, mock);

        Test.startTest();
        mgmt_SocialFeedAPI.getFeed();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode, 'Endpoint should always answer 200');
        return (Map<String, Object>) JSON.deserializeUntyped(RestContext.response.responseBody.toString());
    }

    private static List<Object> postsOf(Map<String, Object> result) {
        return (List<Object>) result.get('posts');
    }

    private static Map<String, Object> platformsOf(Map<String, Object> result) {
        return (Map<String, Object>) result.get('platforms');
    }

    // ---------------------------------------------------------
    // Tests
    // ---------------------------------------------------------
    @isTest
    static void noActiveConfigs_returnsEmptyFeed() {
        Map<String, Object> result = callFeed(new List<Integration_API__mdt>(), new SocialMock());

        System.assertEquals(0, postsOf(result).size(), 'No configs means no posts');
        System.assertEquals(0, platformsOf(result).size(), 'No configs means no platforms');
    }

    @isTest
    static void linkedIn_withImages_returnsAllPosts() {
        Map<String, Object> result = callFeed(
            new List<Integration_API__mdt>{ cfg('LinkedIn', LI_BASE + '/', 5, true) }, new SocialMock());

        List<Object> posts = postsOf(result);
        System.assertEquals('ok', platformsOf(result).get('linkedin'));
        System.assertEquals(4, posts.size());

        Map<String, Object> first = (Map<String, Object>) posts[0];
        System.assertEquals('li-urn:li:share:1', first.get('id'));
        System.assertEquals('linkedin', first.get('source'));
        System.assertEquals('Single image post', first.get('text'));
        System.assertEquals('https://img.test/download.jpg', first.get('image'));
        System.assert(String.valueOf(first.get('publishedAt')).endsWith('Z'), 'Date should be ISO format');

        // article thumbnail and multi image posts also get an image
        System.assertEquals('https://img.test/download.jpg', ((Map<String, Object>) posts[1]).get('image'));
        System.assertEquals('https://img.test/download.jpg', ((Map<String, Object>) posts[2]).get('image'));
        // text only post has no image
        System.assertEquals(null, ((Map<String, Object>) posts[3]).get('image'));
    }

    @isTest
    static void linkedIn_fetchImagesOff_andDefaultCount_returnsNoImages() {
        // Max_Records__c = null covers the default count of 10
        Map<String, Object> result = callFeed(
            new List<Integration_API__mdt>{ cfg('linkedin', LI_BASE, null, false) }, new SocialMock());

        List<Object> posts = postsOf(result);
        System.assertEquals(4, posts.size());
        for (Object p : posts) {
            System.assertEquals(null, ((Map<String, Object>) p).get('image'), 'Images are switched off');
        }
    }

    @isTest
    static void linkedIn_imageCallFails_postStillReturned() {
        SocialMock mock = new SocialMock();
        mock.imageStatus = 500;

        Map<String, Object> result = callFeed(
            new List<Integration_API__mdt>{ cfg('linkedin', LI_BASE, 5, true) }, mock);

        System.assertEquals('ok', platformsOf(result).get('linkedin'), 'Image failure must not fail the platform');
        System.assertEquals(4, postsOf(result).size());
        System.assertEquals(null, ((Map<String, Object>) postsOf(result)[0]).get('image'));
    }

    @isTest
    static void linkedIn_apiError_reportedInPlatforms() {
        SocialMock mock = new SocialMock();
        mock.postsStatus = 401;

        Map<String, Object> result = callFeed(
            new List<Integration_API__mdt>{ cfg('linkedin', LI_BASE, 5, true) }, mock);

        System.assertEquals(0, postsOf(result).size());
        System.assert(String.valueOf(platformsOf(result).get('linkedin')).contains('HTTP 401'),
            'Error message should carry the HTTP status');
    }

    @isTest
    static void youTube_returnsVideosWithDetails() {
        Map<String, Object> result = callFeed(
            new List<Integration_API__mdt>{ cfg('youtube', YT_BASE, 10, false) }, new SocialMock());

        List<Object> posts = postsOf(result);
        System.assertEquals('ok', platformsOf(result).get('youtube'));
        // private video and the item without resourceId are skipped
        System.assertEquals(3, posts.size());

        Map<String, Object> v1 = (Map<String, Object>) posts[0];
        System.assertEquals('yt-vid1', v1.get('id'));
        System.assertEquals('Owner Channel', v1.get('channel'));
        System.assertEquals('1500', v1.get('viewCount'));
        System.assertEquals('PT5M', v1.get('duration'));
        System.assertEquals('https://yt.test/max.jpg', v1.get('thumbnail'));

        Map<String, Object> v2 = (Map<String, Object>) posts[1];
        System.assertEquals('Fallback Channel', v2.get('channel'), 'Falls back to channelTitle');
        System.assertEquals('https://yt.test/high.jpg', v2.get('thumbnail'));

        Map<String, Object> v4 = (Map<String, Object>) posts[2];
        System.assertEquals(null, v4.get('viewCount'), 'No details for this video');
        System.assertEquals(null, v4.get('duration'));
        System.assertEquals(null, v4.get('thumbnail'), 'No known thumbnail size');
    }
    
    @isTest
    static void youTube_defaultLimit_whenMaxRecordsIsNull() {
    // Max_Records__c = null covers the default limit of 24
    Map<String, Object> result = callFeed(
        new List<Integration_API__mdt>{ cfg('youtube', YT_BASE, null, false) }, new SocialMock());

    System.assertEquals('ok', platformsOf(result).get('youtube'));
    System.assertEquals(3, postsOf(result).size());
}

    @isTest
    static void youTube_cappedLimit_whenMaxRecordsAbove50() {
    // 500 gets capped to 50 by Math.min
    Map<String, Object> result = callFeed(
        new List<Integration_API__mdt>{ cfg('youtube', YT_BASE, 500, false) }, new SocialMock());

    System.assertEquals('ok', platformsOf(result).get('youtube'));
    System.assertEquals(3, postsOf(result).size());
}

    @isTest
    static void youTube_onlyPrivateVideos_returnsEmptyButOk() {
        SocialMock mock = new SocialMock();
        mock.allPrivate = true;

        Map<String, Object> result = callFeed(
            new List<Integration_API__mdt>{ cfg('youtube', YT_BASE, 10, false) }, mock);

        System.assertEquals(0, postsOf(result).size());
        System.assertEquals('ok', platformsOf(result).get('youtube'));
    }

    @isTest
    static void youTube_apiError_reportedInPlatforms() {
        SocialMock mock = new SocialMock();
        mock.youtubeStatus = 403;

        Map<String, Object> result = callFeed(
            new List<Integration_API__mdt>{ cfg('youtube', YT_BASE, 10, false) }, mock);

        System.assertEquals(0, postsOf(result).size());
        System.assert(String.valueOf(platformsOf(result).get('youtube')).contains('HTTP 403'));
    }

    @isTest
    static void unsupportedPlatform_isReportedNotSupported() {
        Map<String, Object> result = callFeed(
            new List<Integration_API__mdt>{ cfg('Instagram', 'https://insta.test', 5, false) }, new SocialMock());

        System.assertEquals(0, postsOf(result).size());
        System.assertEquals('error: not supported yet', platformsOf(result).get('instagram'));
    }

    @isTest
    static void oneFailingPlatform_doesNotBreakTheOthers() {
        SocialMock mock = new SocialMock();
        mock.postsStatus = 500; // LinkedIn fails, YouTube works

        Map<String, Object> result = callFeed(new List<Integration_API__mdt>{
            cfg('linkedin',  LI_BASE, 5, false),
            cfg('youtube',   YT_BASE, 10, false),
            cfg('facebook',  'https://fb.test', 5, false)
        }, mock);

        Map<String, Object> platforms = platformsOf(result);
        System.assert(String.valueOf(platforms.get('linkedin')).startsWith('error'));
        System.assertEquals('ok', platforms.get('youtube'));
        System.assertEquals('error: not supported yet', platforms.get('facebook'));
        System.assertEquals(3, postsOf(result).size(), 'YouTube posts still returned');
    }
}