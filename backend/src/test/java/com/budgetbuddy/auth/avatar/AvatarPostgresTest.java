package com.budgetbuddy.auth.avatar;
import com.budgetbuddy.auth.*;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.http.Cookie;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.*;
import java.nio.file.*;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
@SpringBootTest(properties={"spring.datasource.url=${BB_TEST_DB_URL}","spring.datasource.username=bb_test","spring.datasource.password=bb_local_acceptance","budgetbuddy.alert-worker.scheduler-enabled=false","budgetbuddy.push.worker-enabled=false","budgetbuddy.push.transport-mode=simulated","budgetbuddy.ai.mode=simulated"})
@AutoConfigureMockMvc @ActiveProfiles("postgres")
class AvatarPostgresTest {
 @Autowired MockMvc mvc; @Autowired JdbcTemplate db; @Autowired ObjectMapper json;
 @Autowired UserRepository users; @Autowired AuthService auth;
 @MockBean AvatarStorage storage;
 int a,b;String token;List<String> uploaded,deleted;
 @BeforeEach void setup(){
  uploaded=new ArrayList<>();deleted=new ArrayList<>();reset(storage);
  a=users.saveAndFlush(new UserEntity("Avatar A",UUID.randomUUID()+"@avatar.test","unused")).getId();
  b=users.saveAndFlush(new UserEntity("Avatar B",UUID.randomUUID()+"@avatar.test","unused")).getId();
  token=UUID.randomUUID().toString();auth.registerToken(token,a);
  when(storage.isConfigured()).thenReturn(true);
  when(storage.upload(anyInt(),any(byte[].class))).thenAnswer(call->{String id=AvatarStorage.namespacePrefix(call.getArgument(0))+UUID.randomUUID();uploaded.add(id);return new AvatarStorage.StoredAvatar(id,"https://res.cloudinary.com/test/image/upload/v1/"+id);});
  doAnswer(call->{String id=call.getArgument(0);assertEquals(0,db.queryForObject("SELECT count(*) FROM users WHERE avatar_public_id=?",Integer.class,id),"remote delete only after DB no longer references asset");deleted.add(id);return null;}).when(storage).delete(anyString());
 }
 MockMultipartFile png() throws Exception{return new MockMultipartFile("file","not-trusted.extension","image/png",TestImages.png());}
 MvcResult upload(MockMultipartFile file,int expected) throws Exception{return mvc.perform(multipart("/api/auth/me/avatar").file(file).header("Authorization","Bearer "+token)).andExpect(status().is(expected)).andReturn();}
 String asset(int id){return db.queryForObject("SELECT avatar_public_id FROM users WHERE id=?",String.class,id);}
 String url(int id){return db.queryForObject("SELECT avatar_url FROM users WHERE id=?",String.class,id);}
 void old(){db.update("UPDATE users SET avatar_public_id=?,avatar_url=? WHERE id=?",AvatarStorage.namespacePrefix(a)+"old","https://legacy.test/old.png",a);}
 @Test void bearerUploadPersistsOwnedAssetWithoutLeakingPublicId() throws Exception {var result=upload(png(),200);assertEquals(a,json.readTree(result.getResponse().getContentAsString()).path("id").asInt());assertTrue(AvatarStorage.ownedBy(a,asset(a)));assertFalse(result.getResponse().getContentAsString().contains("avatarPublicId"));assertEquals(1,uploaded.size());}
 @Test void replacementDeletesOldOnlyAfterCommit() throws Exception {old();String old=asset(a);upload(png(),200);assertNotEquals(old,asset(a));assertEquals(List.of(old),deleted);}
 @Test void removalClearsThenDeletes() throws Exception {old();String old=asset(a);mvc.perform(delete("/api/auth/me/avatar").header("Authorization","Bearer "+token)).andExpect(status().isOk()).andExpect(jsonPath("$.avatarUrl").isEmpty());assertNull(asset(a));assertEquals(List.of(old),deleted);}
 @Test void removalIsIdempotentWithoutProvider() throws Exception {when(storage.isConfigured()).thenReturn(false);for(int n=0;n<2;n++)mvc.perform(delete("/api/auth/me/avatar").header("Authorization","Bearer "+token)).andExpect(status().isOk());assertTrue(deleted.isEmpty());}
 @Test void providerFailurePreservesOldAvatar() throws Exception {old();when(storage.upload(anyInt(),any())).thenThrow(AvatarException.uploadFailed());upload(png(),502);assertEquals(AvatarStorage.namespacePrefix(a)+"old",asset(a));assertEquals("https://legacy.test/old.png",url(a));assertTrue(deleted.isEmpty());}
 @Test void persistenceFailureRollsBackAndDeletesNewUpload() throws Exception {old();String constraint="avatar_test_"+a;db.execute("ALTER TABLE users ADD CONSTRAINT "+constraint+" CHECK(id<>"+a+" OR avatar_public_id='"+asset(a)+"')");try{upload(png(),500);assertEquals(AvatarStorage.namespacePrefix(a)+"old",asset(a));assertEquals("https://legacy.test/old.png",url(a));assertEquals(uploaded,deleted);}finally{db.execute("ALTER TABLE users DROP CONSTRAINT "+constraint);}}
 @Test void malformedImageNeverReachesProvider() throws Exception {upload(new MockMultipartFile("file","x.png","image/png","not an image".getBytes()),400);assertTrue(uploaded.isEmpty());}
 @Test void oversizedFileNeverReachesProvider() throws Exception {upload(new MockMultipartFile("file","x.png","image/png",new byte[5*1024*1024+1]),413);assertTrue(uploaded.isEmpty());}
 @Test void oversizeDimensionsNeverReachProvider() throws Exception {upload(new MockMultipartFile("file","x.png","image/png",TestImages.image("png",4097,1)),400);assertTrue(uploaded.isEmpty());}
 @Test void unconfiguredProviderReturns503AndPreservesOld() throws Exception {old();when(storage.isConfigured()).thenReturn(false);var r=upload(png(),503);assertEquals("AVATAR_STORAGE_NOT_CONFIGURED",json.readTree(r.getResponse().getContentAsString()).path("code").asText());assertEquals(AvatarStorage.namespacePrefix(a)+"old",asset(a));assertTrue(uploaded.isEmpty());}
 @Test void anonymousCannotUpload() throws Exception {int status=mvc.perform(multipart("/api/auth/me/avatar").file(png())).andReturn().getResponse().getStatus();assertTrue(status==401||status==403);assertTrue(uploaded.isEmpty());}
 @Test void suppliedUserIdCannotChangeAnotherAccount() throws Exception {mvc.perform(multipart("/api/auth/me/avatar").file(png()).param("userId",String.valueOf(b)).header("Authorization","Bearer "+token)).andExpect(status().isOk()).andExpect(jsonPath("$.id").value(a));assertNull(asset(b));}
 @Test void foreignProviderAssetIsRejectedAndNeverDeleted() throws Exception {when(storage.upload(anyInt(),any())).thenReturn(new AvatarStorage.StoredAvatar(AvatarStorage.namespacePrefix(b)+"foreign","https://res.cloudinary.com/x"));upload(png(),502);verify(storage,never()).delete(any());assertNull(asset(a));}
 @Test void insecureProviderUrlIsRejectedAndNewOwnedAssetCleaned() throws Exception {String id=AvatarStorage.namespacePrefix(a)+"badurl";when(storage.upload(anyInt(),any())).thenReturn(new AvatarStorage.StoredAvatar(id,"http://insecure.test/image"));upload(png(),502);assertEquals(List.of(id),deleted);assertNull(asset(a));}
 @Test void failedRemoteCleanupDoesNotUndoCommittedReplacement() throws Exception {old();doThrow(new IllegalStateException("test double failure")).when(storage).delete(asset(a));upload(png(),200);assertNotEquals(AvatarStorage.namespacePrefix(a)+"old",asset(a));}
 @Test void profileUpdateCannotSetArbitraryAvatarUrl() throws Exception {old();mvc.perform(put("/api/auth/me").header("Authorization","Bearer "+token).contentType("application/json").content("{\"name\":\"Avatar A\",\"avatarUrl\":\"https://attacker.test/x\"}")).andExpect(status().isOk());assertEquals("https://legacy.test/old.png",url(a));}
 record Session(Cookie cookie,String csrf,int id){}
 Session register(String email) throws Exception {var t=mvc.perform(get("/api/auth/csrf")).andReturn();var cookie=t.getResponse().getCookie("SESSION");String csrf=json.readTree(t.getResponse().getContentAsString()).path("token").asText();var r=mvc.perform(post("/api/auth/register").cookie(cookie).header("X-XSRF-TOKEN",csrf).contentType("application/json").content(json.writeValueAsString(Map.of("name","Cookie account","email",email,"password","testPassword123")))).andExpect(status().isOk()).andReturn();return new Session(r.getResponse().getCookie("SESSION"),csrf,json.readTree(r.getResponse().getContentAsString()).path("user").path("id").asInt());}
 @Test void multipartCookieCsrfRejectsMissingAndAcceptsValid() throws Exception {var s=register(UUID.randomUUID()+"@avatar.test");mvc.perform(multipart("/api/auth/me/avatar").file(png()).cookie(s.cookie())).andExpect(status().isForbidden());assertTrue(uploaded.isEmpty());mvc.perform(multipart("/api/auth/me/avatar").file(png()).cookie(s.cookie()).header("X-XSRF-TOKEN",s.csrf())).andExpect(status().isOk()).andExpect(jsonPath("$.id").value(s.id()));}
 @Test void invalidBearerNeverFallsBackToCookie() throws Exception {var s=register(UUID.randomUUID()+"@avatar.test");int status=mvc.perform(multipart("/api/auth/me/avatar").file(png()).cookie(s.cookie()).header("X-XSRF-TOKEN",s.csrf()).header("Authorization","Bearer invalid")).andReturn().getResponse().getStatus();assertTrue(status==401||status==403);assertTrue(uploaded.isEmpty());}
 @Test void cookieAccountSwitchChangesOnlyNewAccount() throws Exception {var first=register(UUID.randomUUID()+"@avatar.test");String email=UUID.randomUUID()+"@avatar.test";var second=register(email);var login=mvc.perform(post("/api/auth/login").cookie(first.cookie()).header("X-XSRF-TOKEN",first.csrf()).contentType("application/json").content(json.writeValueAsString(Map.of("email",email,"password","testPassword123")))).andExpect(status().isOk()).andReturn();Cookie switched=login.getResponse().getCookie("SESSION");mvc.perform(multipart("/api/auth/me/avatar").file(png()).cookie(switched).header("X-XSRF-TOKEN",first.csrf())).andExpect(status().isOk()).andExpect(jsonPath("$.id").value(second.id()));assertNull(asset(first.id()));}
 @Test void integratedOpenApiMatchesCommittedArtifact() throws Exception {var r=mvc.perform(get("/v3/api-docs")).andExpect(status().isOk()).andReturn();assertEquals(json.readTree(Files.readString(Path.of("../docs/api/openapi.json"))),json.readTree(r.getResponse().getContentAsByteArray()));mvc.perform(get("/swagger-ui/index.html")).andExpect(status().isOk());}
 @Test void frameworkClientErrorsAreNot500() throws Exception {mvc.perform(patch("/api/auth/me/avatar").header("Authorization","Bearer "+token)).andExpect(status().isMethodNotAllowed());mvc.perform(get("/api/no-such-route").header("Authorization","Bearer "+token)).andExpect(status().isNotFound());}
}
